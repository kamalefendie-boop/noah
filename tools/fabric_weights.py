import numpy as np

# Веса уже подготовлены в исходнике вместе с костью плаща (#496): голова, челюсть и ворот
# разведены вручную, общее сглаживание их портит.
READY = {'goblin_chief'}


def soften(names, v, b, w, tri, key, hands):
    # Склеиваем дубликаты на UV-швах только для расчёта весов.
    _, idx, group = np.unique(np.rint(v * 100000).astype('i'), axis=0,
                              return_index=True, return_inverse=True)
    group = group.ravel()
    pos = v[idx]
    bones = [i for i, name in enumerate(names) if name.endswith(
        ('Leg', 'Foot', 'Hips', 'Spine', 'Chest', 'Neck', 'Head', 'Shoulder', 'Arm',
         'Cape', 'Apron', '.L', '.R', 'Hand'))]
    raw = np.zeros((len(idx), len(names)), dtype='f')
    np.add.at(raw, (np.arange(len(idx))[:, None], b[idx]), w[idx])
    # Свисающие между ногами лоскуты не должны следовать за голенью.
    # Выделяем отдельные части по связности ниже пояса, включая швы.
    limit = dict(goblin=.52, goblin_chief=.58, goblin_archer=.55, spearman=.64,
                 goblin_scavenger=.53, yon=.59).get(key)
    if limit:
        faces = group[tri]
        a, d = faces.ravel(), np.roll(faces, -1, 1).ravel()
        inside = (pos[a, 1] < limit) & (pos[d, 1] < limit)
        a, d = a[inside], d[inside]
        parent = np.arange(len(pos))
        while True:
            prev = parent.copy()
            np.minimum.at(parent, a, prev[d])
            np.minimum.at(parent, d, prev[a])
            parent = parent[parent]
            if np.array_equal(parent, prev):
                break
        bottom = np.full(len(pos), np.inf)
        np.minimum.at(bottom, parent, pos[:, 1])
        flap = (bottom[parent] > .145) & (pos[:, 1] < limit)
        if 'Cape' in names:
            # В исходной сетке даже пятки вождя частично следовали за плащом.
            # Низ меха сзади соединён с ногами выше щиколоток.
            # На уровне пятки выделяем ноги по глубине и высоте.
            soles = (pos[:, 2] > -.085) & (pos[:, 1] < .28)
            cape = names.index('Cape')
            for side, sign in [('Left', 1), ('Right', -1)]:
                region = soles & (pos[:, 0] * sign > 0)
                amount = raw[region, cape] * np.clip((.28 - pos[region, 1]) / .09, 0, 1)
                ankle = np.clip((pos[region, 1] - .07) / .08, 0, 1)
                raw[region, names.index(side + 'Foot')] += amount * (1 - ankle)
                raw[region, names.index(side + 'LowerLeg')] += amount * ankle
                raw[region, cape] -= amount
            front = (pos[:, 2] > .155) & (pos[:, 1] > .29) & (pos[:, 1] < limit)
            flap |= front & (abs(pos[:, 0]) < .14)
        for side in ['Left','Right']:
            shin, thigh = [names.index(side + s + 'Leg') for s in ['Lower', 'Upper']]
            raw[flap, thigh] += raw[flap, shin]
            raw[flap, shin] = 0
        # Единая опора для узкой центральной полосы, мягкий переход к поясу.
        factor = np.clip((limit - pos[:, 1]) / .125, 0, 1) * flap
        factor *= np.clip((.17 - abs(pos[:, 0])) / .11, 0, 1)
        if 'Cape' in names:
            factor *= np.clip((pos[:, 2]+.06)/.15, 0, 1)
        raw *= 1 - factor[:, None]
        if 'Apron' in names:
            raw[:, names.index('Apron')] += factor
        else:
            for side in ['Left', 'Right']:
                raw[:, names.index(side + 'UpperLeg')] += factor * .5
    local = raw[:, bones]
    mobile = local.sum(1) > 0.999
    # Не распространяем веса пальцев, обуви и лица на подвижные сгибы.
    mobile &= (pos[:, 1] > .105) & (np.abs(pos[:, 0]) < .79)
    faces = group[tri]
    a, d = faces.ravel(), np.roll(faces, -1, 1).ravel()
    ok = mobile[a] & mobile[d] & (a != d)
    a, d = a[ok], d[ok]
    a, d = np.r_[a, d], np.r_[d, a]
    length = np.linalg.norm(pos[a] - pos[d], axis=1)
    kernel = 1.0 / np.maximum(.003, length)**1.5
    degree = np.bincount(a, kernel, minlength=len(idx))
    kernel /= degree[a]
    active = degree > 0
    for column in local.T:
        weights = column.astype(float)
        for _ in range(40):
            avg = np.bincount(a, kernel * weights[d], minlength=len(idx))
            weights = .2 * weights + .8 * avg
        weights[~active] = column[~active]
        column[:] = weights
    # Плавно сводим правку к нулю возле стоп и кистей.
    fade = np.clip((pos[:, 1] - .105) / .12, 0, 1)
    fade *= np.clip((.79 - np.abs(pos[:, 0])) / .16, 0, 1)
    raw[:, bones] += fade[:, None] * (local - raw[:, bones])
    # На воротнике пять сравнимых весов. Перед упаковкой в четыре
    # объединяем плечо с грудной клеткой по мере приближения к шее.
    collar = np.clip((raw[:, names.index('Neck')] + raw[:, names.index('Head')]) / .24, 0, 1)
    for side in ['Left', 'Right']:
        shoulder = names.index(side + 'Shoulder')
        share = raw[:, shoulder] * collar
        raw[:, names.index('UpperChest')] += share
        raw[:, shoulder] -= share
    select = np.argsort(-raw, axis=1)[:, :4]
    out = np.take_along_axis(raw, select, axis=1)
    out /= np.maximum(out.sum(1, keepdims=True), .00001)
    # На шве с отдельной сеткой кисти оставляем исходный порядок привязок.
    chosen, result = select[group].astype('i'), out[group]
    triples = np.dtype((np.void, v.dtype.itemsize * 3))
    seam = np.isin(v.view(triples).ravel(), hands.view(triples).ravel())
    # Импорт отбрасывает доли меньше 1/65535, поэтому сумма у шва — снова до единицы.
    chosen[seam], result[seam] = b[seam], w[seam] / w[seam].sum(1, keepdims=True)
    return chosen, result


if __name__ == '__main__':
    import sys
    import json
    with open(sys.argv[1], 'rb') as src:
        names, n, size, key = json.loads(src.readline())
        vertices = np.fromfile(src, '<f4', n * 3).reshape(n, 3)
        joints = np.fromfile(src, '<i4', n * 4).reshape(n, 4)
        weights = np.fromfile(src, '<f4', n * 4).reshape(n, 4)
        indices = np.fromfile(src, '<i4', size).reshape(-1, 3)
        hands = np.fromfile(src, '<f4').reshape(-1, 3)
    if key in READY:
        b, w = joints, weights / weights.sum(1, keepdims=True)
    else:
        b, w = soften(names, vertices, joints, weights, indices, key, hands)
    assert np.isfinite(w).all() and np.allclose(w.sum(1), 1)
    with open(sys.argv[1], 'wb') as dst:
        b.astype('<i4').tofile(dst)
        (np.round(w * 65535) / 65535).astype('<f4').tofile(dst)
