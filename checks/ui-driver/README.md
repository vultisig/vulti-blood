# Linux driver comparison

Run on Linux x86-64 with the app's 0.0.23 environment, the matching UI std
store, Clang, LLD 19 and GNU readelf. Set UI_REV to the Linux toolkit
revision. For a headless host use a revision that supplies
blood_linux_started_again in the fallback shell too. Set LLD to the absolute
linker path if ld.lld-19 is outside PATH.

    checks/ui-driver/test.sh
    checks/ui-driver/build.sh /absolute/path/to/new-folder

The build uses the Linux desktop workspace and the Mac argument dispatcher
in the generated workspace only. It links the same objects with driver.c and
no_driver.c, keeps both maps, checks argument refusal and runs the two- and
three-device walks over test folders. Use LLD for section garbage collection.
GNU ld retained the unused walk help in a shared string section here.

The comparison covers sized ELF functions in .text except the C switch
vulti_app_words. It compares machine bytes outside relocation fields,
relocation names and addends, direct PC-relative destinations, input section
offsets and merged constant values. For PLT and GOT imports it checks the
symbolic references, not dynamic loader state. It does not prove runtime
coverage of real device services or replace the arm64 Mach-O check in
mac/ui-shell/app.sh --driver. No installer or release target is changed.
