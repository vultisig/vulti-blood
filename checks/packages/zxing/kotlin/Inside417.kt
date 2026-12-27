package com.google.zxing.pdf417.decoder

import com.google.zxing.ChecksumException
import com.google.zxing.FormatException
import com.google.zxing.pdf417.decoder.ec.ErrorCorrection

/** As PDF417ScanningDecoder.decodeCodewords from the mending on. */
fun pdfText(words: IntArray, checks: Int, missing: IntArray): String {
    ErrorCorrection().decode(words, checks, missing)
    if (words.size < 4 || words[0] > words.size) throw FormatException.getFormatInstance()
    if (words[0] == 0) { if (checks < words.size) words[0] = words.size - checks else throw FormatException.getFormatInstance() }
    return DecodedBitStreamParser.decode(words, "0").text
}
