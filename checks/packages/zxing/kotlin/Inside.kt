// ZXing's readers of a code's data, which its own package alone may call.
package com.google.zxing.qrcode.decoder

fun qrText(data: ByteArray, version: Int): String = DecodedBitStreamParser.decode(data, Version.getVersionForNumber(version), null, mapOf(com.google.zxing.DecodeHintType.TRY_HARDER to true)).text
