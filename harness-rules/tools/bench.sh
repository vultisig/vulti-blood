T=/Users/dev/Dev/Vulti/vulti-blood/target/m-smallrules; J=$(cat $T/java); JNA=/Users/dev/Dev/Vulti/vulti/bindings/kotlin-smoke/lib/jna-5.17.0.jar
for x in base:off new:off new:on; do o=${x%:*}; r=${x#*:}; echo "kt $o $r: $($J -cp $T/$o/rules.jar:$JNA -Djna.library.path=$T/$o -Dvulti.test=1 -Dvulti.rust=$r MainKt bench $T/bench | tr '\n' ' ')"; done
for x in base/swift-off new/swift-off new/swift-on; do echo "$x: $($T/$x bench $T/bench | tr '\n' ' ')"; done
