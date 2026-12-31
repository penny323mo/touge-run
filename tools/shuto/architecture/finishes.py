"""C1 facing materials. The tint is cladding, not a pre-lit photograph."""

# Integer values travel in the alpha byte of the indexed mesh colours.
PIER, RIBBON, BALCONY, HOTEL, CURTAIN, MASONRY, BRICK, LOUVRE = range(20,28)
FACADE = {
    # Physical pitch and the palette of exterior materials.
    PIER: (2.78, ('c6bfae','bab7af','aba7a1','b4afa3','b8b3a9','948675')),
    RIBBON: (2.32, ('b7beb9','c9c6bc','bebcbb','bab9b0','c9beac','a7a8a5')),
    BALCONY: (3.61, ('d9d0bd','c5bead','bab5aa','cbac94','968174','ccbfb4')),
    HOTEL: (3.38, ('85796a','857e78','998f7f','aa937f','8c8381','b5ae9e')),
    CURTAIN: (1.99, ('788890','a7b2b6','7c8f96','697e85','a2afaf','708489')),
    MASONRY: (3.15, ('a29483','a7a199','ad9f8d','b4aa99','928a7f','97948d')),
    BRICK: (2.95, ('875e4c','8d6b59','836658','796351','77584a','967565')),
    LOUVRE: (1.85, ('6f7376','576067','6f7476','7b837f','87837d','898f92')),
}

# Prominent frontages identified by projecting the survey plans from the
# driving cameras. These are art directions, not surveyed window colours.
FINISH = {
    '71e795df': (BALCONY,'c4b8a0'), '3ffb3ed6': (PIER,'bcae97'),
    'fa026b5c': (RIBBON,'9f9c94'), 'b4432d3b': (PIER,'a49d91'),
    '851beefc': (RIBBON,'baa990'), '79951f82': (PIER,'c2b9a8'),
    '953664c8': (MASONRY,'928374'), 'b3f803f9': (BALCONY,'cdbfa8'),
    'b81bbbc4': (PIER,'b7af9e'), 'a86a43e3': (RIBBON,'b6b3a5'),
    '4cea8d0a': (PIER,'958a78'), 'c39d5b96': (HOTEL,'8d776a'),
    'a289d0fc': (RIBBON,'afa897'), 'a41c6858': (PIER,'ccc6b7'),
    '874ae7cd': (BALCONY,'936556'), 'c205096d': (CURTAIN,'657279'),
    '4d1c1f55': (LOUVRE,'59697b'), '548a6371': (BRICK,'42474b'),
    'd004543d': (RIBBON,'c7c8c3'), '0b9885b7': (PIER,'a99b83'),
    '5f329865': (PIER,'918980'), 'c0169f73': (LOUVRE,'8e8d86'),
    'd881f3c1': (RIBBON,'c1b9aa'), '925e25f4': (MASONRY,'75695d'),
    '8efa2b47': (PIER,'ada393'), 'cd2df943': (RIBBON,'bbb9ae'),
    '4371db8a': (RIBBON,'b0a79a'), 'fb9520d3': (PIER,'a79b8d'),
    # Otemachi and Marunouchi seen across the palace grounds. Alternate the
    # dark green glazing, stone casings and the older horizontal ribbons.
    '1adfa46d': (RIBBON,'899691'), '0cb73b02': (CURTAIN,'526b70'),
    '104b6adf': (LOUVRE,'777b77'), 'a98349a1': (PIER,'aa9c84'),
    '39bebf14': (LOUVRE,'887f75'), '5448beba': (RIBBON,'9da8a4'),
    '66be0e64': (PIER,'a59480'), '413a3165': (LOUVRE,'647980'),
    # Glazed office towers on the approaches to Nihombashi and Shiodome.
    '2c5b0807': (CURTAIN,'63818d'), 'b75139d8': (CURTAIN,'687b81'),
}


def surface(b, station):
    """Choose a form by mass, use and neighbourhood, retaining the true site."""
    if b.id in FINISH:
        return FINISH[b.id]
    usage=b.row['u']
    n=b.seed
    h=b.height
    historic=8300<=station<9420
    if usage==403:
        kind=HOTEL if h<96. else CURTAIN
    elif b.residential:
        if h<16.:
            kind=(PIER,BRICK,MASONRY)[n%3]
        else:
            kind=BALCONY
    elif usage in (421,422,431):
        kind=MASONRY if historic else (RIBBON,PIER)[n%2]
    elif h>83.:
        kind=(CURTAIN,CURTAIN,CURTAIN,LOUVRE,RIBBON)[n%5]
    elif historic:
        kind=(PIER,MASONRY,RIBBON,BRICK,LOUVRE,MASONRY)[n%6]
    elif 600<=station<2100 and h<38.:
        kind=(PIER,BRICK,RIBBON,PIER)[n%4]
    elif h>37.:
        kind=(RIBBON,CURTAIN,PIER,RIBBON,LOUVRE)[n%5]
    else:
        kind=(PIER,PIER,RIBBON,MASONRY,BRICK,RIBBON)[n%6]
    return kind,FACADE[kind][1][(n>>10)%6]


def bays(length, mode):
    return max(1, round(length/FACADE[mode][0]))


def grid(seed, width, floors, start=0.):
    """One architectural bay spans 2.5 by 3 UV metres in the C1 shader.

    Integer phase selects different rows of blinds per address. The same
    corner viewed from either direction keeps its lights and blind state.
    """
    left = 2.5*((seed>>5)%31)
    right = left+2.5*width
    y = 3.*((seed>>13)%29)
    return ((left,start+y),(right,start+y),(right,y+floors*3.),(left,y+floors*3.))
