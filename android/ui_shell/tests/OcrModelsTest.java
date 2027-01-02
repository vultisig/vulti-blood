package com.vulti.blood;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;

// Run with assertions enabled. First argument is a fresh test directory.
public final class OcrModelsTest {
    public static void main(String[] args) throws Exception {
        File root = new File(args[0]);
        Path fixtures = Path.of(args[1]);
        OcrModels models = new OcrModels(root);
        assert !models.ready();
        try {
            models.install((url, size) -> new byte[size]);
            throw new AssertionError("accepted a corrupt model");
        } catch (IOException expected) { assert !models.ready(); }
        int[] count = {0};
        OcrModels.Download download = (url, size) -> {
            assert url.startsWith("https://raw.githubusercontent.com/vultisig/vulti-blood/");
            count[0]++;
            byte[] bytes = Files.readAllBytes(fixtures.resolve(url.substring(url.lastIndexOf('/') + 1)));
            assert bytes.length == size;
            return bytes;
        };
        try {
            models.install((url, size) -> {
                if (url.endsWith("rec.ort")) throw new IOException();
                return download.get(url, size);
            });
            throw new AssertionError("unexpected install");
        } catch (IOException expected) { assert !models.ready(); }
        models.install(download);
        assert count[0] == 3 && models.ready();
        OcrModels offline = new OcrModels(root);
        assert offline.ready();
        offline.install((url, size) -> { throw new AssertionError("downloaded twice"); });
        assert offline.asset("ocr/../det.ort") == null;
        assert Arrays.equals(offline.asset("ocr/rec.ort"), Files.readAllBytes(fixtures.resolve("rec.ort")));
        Path dict = root.toPath().resolve("ocr-en-v3-1/en_dict.txt");
        Files.write(dict, new byte[190]);
        assert offline.asset("ocr/en_dict.txt") == null && !offline.ready();
        offline.install(download);
        assert count[0] == 4 && offline.ready();
        System.out.println("Passed integrity, retry, offline reuse and repair");
    }
}
