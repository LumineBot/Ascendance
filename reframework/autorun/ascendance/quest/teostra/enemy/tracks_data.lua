local angry = { isLevel2Effect = false, isAngryEffect = true }

return {
    [2] = {
        [28] = {
            { name = "DustIgnition", first = 30 },
        },
        [29] = {
            { name = "DustIgnition", first = 30 },
        },
        [30] = {
            { name = "DustIgnition", first = 30 },
        },
        [34] = {
            { name = "DustIgnition", first = 15 },
        },
        [38] = {
            { name = "DustIgnition", first = 15 },
        },
        [56] = {
            { name = "AngryEffectStopTrack", first = 42, stop = 57, props = angry },
            { name = "DustIgnition", first = 87 },
        },
        [57] = {
            { name = "AngryEffectStopTrack", first = 42, stop = 57, props = angry },
            { name = "DustIgnition", first = 87 },
        },
        [60] = {
            { name = "AngryEffectStopTrack", first = 80, stop = 134, props = angry },
            { name = "DustIgnition", first = 149 },
        },
        [61] = {
            { name = "AngryEffectStopTrack", first = 80, stop = 134, props = angry },
            { name = "DustIgnition", first = 149 },
        },
        [67] = {
            { name = "AngryEffectStopTrack", first = 61, stop = 123, props = angry },
            { name = "DustIgnition", first = 116 },
        },
        [68] = {
            { name = "AngryEffectStopTrack", first = 61, stop = 123, props = angry },
            { name = "DustIgnition", first = 116 },
        },
        [69] = {
            { name = "AngryEffectStopTrack", first = 61, stop = 123, props = angry },
            { name = "DustIgnition", first = 116 },
        },
        [70] = {
            { name = "AngryEffectStopTrack", first = 61, stop = 123, props = angry },
            { name = "DustIgnition", first = 116 },
        },
    },
    [4] = {
        [20] = {
            { name = "BarrierSealedConditionEnd", first = 20, page = 0, needs = 0x80000000 },
            { name = "AngryEnd", first = 27, page = 1, needs = 0x4 },
        },
        [21] = {
            { name = "BarrierSealedConditionEnd", first = 20, page = 0, needs = 0x80000000 },
            { name = "AngryEnd", first = 27, page = 1, needs = 0x4 },
        },
        [23] = {
            { name = "BarrierSealedConditionEnd", first = 48, page = 0, needs = 0x80000000 },
        },
        [54] = {
            { name = "BarrierSealedConditionEnd", first = 41, page = 0, needs = 0x80000000 },
        },
        [55] = {
            { name = "BarrierSealedConditionEnd", first = 41, page = 0, needs = 0x80000000 },
        },
    },
    [8] = {
        [1] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 44, props = angry },
        },
        [2] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 44, props = angry },
        },
        [8] = {
            { name = "AngryEffectStopTrack", first = 78, stop = 156, props = angry },
            { name = "DustIgnition", first = 118 },
        },
        [9] = {
            { name = "AngryEffectStopTrack", first = 78, stop = 156, props = angry },
            { name = "DustIgnition", first = 118 },
        },
        [10] = {
            { name = "AngryEffectStopTrack", first = 78, stop = 156, props = angry },
            { name = "DustIgnition", first = 118 },
        },
        [11] = {
            { name = "AngryEffectStopTrack", first = 78, stop = 156, props = angry },
            { name = "DustIgnition", first = 118 },
        },
        [23] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 40, props = angry },
        },
        [24] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 40, props = angry },
        },
        [25] = {
            { name = "AngryEffectStopTrack", first = 20, stop = 49, props = angry },
        },
        [26] = {
            { name = "AngryEffectStopTrack", first = 20, stop = 59, props = angry },
        },
        [28] = {
            { name = "AngryEffectStopTrack", first = 20, stop = 49, props = angry },
        },
        [29] = {
            { name = "AngryEffectStopTrack", first = 20, stop = 59, props = angry },
        },
        [50] = {
            { name = "DustIgnition", first = 30 },
        },
        [51] = {
            { name = "DustIgnition", first = 30 },
        },
        [53] = {
            { name = "DustIgnition", first = 30 },
        },
        [54] = {
            { name = "DustIgnition", first = 30 },
        },
        [69] = {
            { name = "DustIgnition", first = 15 },
        },
        [73] = {
            { name = "DustIgnition", first = 15 },
        },
        [91] = {
            { name = "AngryEffectStopTrack", first = 7, stop = 234, props = angry },
        },
        [93] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 260, props = angry },
            { name = "DustIgnition", first = 11 },
        },
        [94] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 260, props = angry },
            { name = "DustIgnition", first = 11 },
        },
        [106] = {
            { name = "DustIgnition", first = 110 },
        },
        [107] = {
            { name = "DustIgnition", first = 110 },
        },
        [124] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 258, props = angry },
            { name = "EndDpsCheck", first = 80 },
            { name = "DustIgnition", first = 91 },
            { name = "BarrierEffectEnable", first = 126, props = { isAngryEffect = true, EnableEffect = false } },
        },
        [136] = {
            { name = "DustIgnition", first = 35 },
        },
        [137] = {
            { name = "DustIgnition", first = 35 },
            { name = "DustIgnition", first = 35 },
        },
        [152] = {
            { name = "DustIgnition", first = 92 },
        },
        [153] = {
            { name = "DustIgnition", first = 92 },
        },
        [188] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 314, props = angry },
        },
        [189] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 314, props = angry },
        },
        [199] = {
            { name = "DustIgnition", first = 9 },
        },
        [203] = {
            { name = "DustIgnition", first = 9 },
        },
        [210] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 301, props = angry },
            { name = "DustIgnition", first = 107 },
        },
        [211] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 301, props = angry },
            { name = "DustIgnition", first = 107 },
        },
        [212] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 301, props = angry },
            { name = "DustIgnition", first = 107 },
        },
        [213] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 301, props = angry },
            { name = "DustIgnition", first = 107 },
        },
        [214] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 301, props = angry },
            { name = "DustIgnition", first = 107 },
        },
        [215] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 301, props = angry },
            { name = "DustIgnition", first = 107 },
        },
        [414] = {
            { name = "BarrierEffectEnable", first = 29, props = { isAngryEffect = false, EnableEffect = true }, page = 0, barred = 0x400 },
        },
        [415] = {
            { name = "BarrierEffectEnable", first = 29, props = { isAngryEffect = false, EnableEffect = true }, page = 0, barred = 0x400 },
        },
        [417] = {
            { name = "BarrierEffectEnable", first = 85, props = { isAngryEffect = true, EnableEffect = true } },
            { name = "DustIgnition", first = 93 },
        },
        [418] = {
            { name = "BarrierEffectEnable", first = 85, props = { isAngryEffect = true, EnableEffect = true } },
            { name = "DustIgnition", first = 93 },
        },
        [426] = {
            { name = "BarrierEffectEnable", first = 30, props = { isAngryEffect = false, EnableEffect = true }, page = 0, barred = 0x400 },
        },
        [430] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 80, props = angry },
        },
        [432] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 80, props = angry },
        },
        [433] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 80, props = angry },
        },
        [435] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 80, props = angry },
        },
        [436] = {
            { name = "BarrierEffectEnable", first = 106, props = { isAngryEffect = true, EnableEffect = true } },
        },
        [439] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 94, props = angry },
        },
        [441] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 94, props = angry },
        },
        [442] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 94, props = angry },
        },
        [444] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 94, props = angry },
        },
        [456] = {
            { name = "DustIgnition", first = 50 },
        },
        [457] = {
            { name = "DustIgnition", first = 50 },
        },
        [462] = {
            { name = "EndDpsCheck", first = 168 },
            { name = "DustIgnition", first = 180 },
        },
        [463] = {
            { name = "EndDpsCheck", first = 168 },
            { name = "DustIgnition", first = 180 },
        },
        [480] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 312, props = angry },
            { name = "BarrierEffectEnable", first = 232, props = { isAngryEffect = false, EnableEffect = false } },
        },
        [481] = {
            { name = "AngryEffectStopTrack", first = 0, stop = 312, props = angry },
            { name = "BarrierEffectEnable", first = 232, props = { isAngryEffect = false, EnableEffect = false } },
        },
        [522] = {
            { name = "DustIgnition", first = 15 },
        },
        [523] = {
            { name = "DustIgnition", first = 15 },
        },
        [559] = {
            { name = "DustIgnition", first = 61 },
        },
        [560] = {
            { name = "DustIgnition", first = 61 },
        },
        [623] = {
            { name = "DustIgnition", first = 83, page = 0, needs = 0x30 },
        },
        [624] = {
            { name = "DustIgnition", first = 83, page = 0, needs = 0x30 },
        },
        [640] = {
            { name = "DustIgnition", first = 0 },
        },
        [641] = {
            { name = "DustIgnition", first = 0 },
        },
    },
}
