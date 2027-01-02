# Offline recognition assets

Vulti downloads one copy of the English PaddleOCR PP-OCRv3 detector, recognizer
and alphabet for document scans, cards and IDs including passport MRZ lines.
The Blood reader in `blood/pkg_ocr` runs the models directly. The Android
worker loads the verified private copy after consent. The APK excludes these files. No ONNX runtime or Google service is
required.

These are byte-for-byte copies of `android/vault/src/main/assets/ocr/` from
`vultisig/vulti` tag `v26.9`. Its `docs/DEPENDENCIES.md` describes the
RapidOCR model sources and conversion. See `THIRD-PARTY-NOTICES.md` for
attribution and Apache-2.0 terms.

| Asset | SHA-256 |
| --- | --- |
| det.ort | 02394b93ef2c1d9de96f69c0f75b705e04c020f920a52c8cb36e56b42b1f4168 |
| rec.ort | 8766d042ff697ba6d25a7d8c53b6b456cd25fc8e2533dbaf254d26f52d95f944 |
| en_dict.txt | 5662df9d2d03f0e8ca0d3b0649d6acbab904b6a14b3d3521463c71c37c668ce3 |
