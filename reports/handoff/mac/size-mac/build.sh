# the unrenamed app at main's pin, linked with a link map; the helpers too, by helpers.sh's own steps. Same back end (libLLVM) as an ordinary build; only the link's driver is cc/clang.
. SCRATCH/e94/env.sh; fk; old; unset UI_REV
export BLOOD_CC=$E/cc/clang BLOOD_RELEASE_CC=libllvm
cd $E/cwd && $V/blood/ui_app/workspace.sh $E/ws; echo "ws rc $?"
cd $E/ws && VB_MAP=$E/app.map blood build app.main --release -o $E/vulti-map; echo "app rc $?"
rm -rf $E/hw; mkdir -p $E/hw; cp -R $V/blood/helpers/relay $V/blood/helpers/mcp $V/blood/helpers/native_host $E/hw/
echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > $E/hw/workspace.blood
sed -i.was -e 's/^const IN_THE_APP: bool = false$/const IN_THE_APP: bool = true/' -e 's/^const APP_FOLDER: str = "Vulti Blood"$/const APP_FOLDER: str = "Vulti Blood Pull"/' $E/hw/relay/place.blood; rm $E/hw/relay/place.blood.was
cd $E/hw && VB_MAP=$E/mcp.map blood build mcp.main --release --opt z -o $E/vulti-mcp; echo "mcp rc $?"; VB_MAP=$E/native_host.map blood build native_host.main --release --opt z -o $E/vulti-native-host; echo "host rc $?"
