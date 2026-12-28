#!/usr/bin/env bash
set -eu

fpm=${1:-fpm}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/include" "$tmp/project/app"
export TEST_PKG_CONFIG_INCLUDE="$tmp/include"
export TEST_PKG_CONFIG_LOG="$tmp/cflags.log"
cat > "$tmp/bin/pkg-config" <<'EOF'
#!/usr/bin/env bash
case " $* " in
  *" --cflags "*)
    test -n "${PKG_CONFIG_ALLOW_SYSTEM_CFLAGS:-}" || exit 1
    touch "$TEST_PKG_CONFIG_LOG"
    printf '%s\n' "-I$TEST_PKG_CONFIG_INCLUDE"
    ;;
  *" --exists "*)
    [[ " $* " == *" hdf5 "* ]]
    ;;
  *" --modversion "*) printf '1.0\n' ;;
  *) exit 0 ;;
esac
EOF
chmod +x "$tmp/bin/pkg-config"
printf 'integer, parameter :: probe = 42\n' > "$tmp/include/probe.inc"
printf 'name = "pkg_config_probe"\ndependencies.hdf5 = "*"\n' > "$tmp/project/fpm.toml"
cat > "$tmp/project/app/main.f90" <<'EOF'
program main
  implicit none
  include 'probe.inc'
  if (probe /= 42) stop 1
end program
EOF
export PATH="$tmp/bin:$PATH"
unset PKG_CONFIG_ALLOW_SYSTEM_CFLAGS
"$fpm" build -C "$tmp/project"
test -f "$TEST_PKG_CONFIG_LOG"
rm -rf "$tmp/project/build" "$TEST_PKG_CONFIG_LOG"
export PKG_CONFIG_ALLOW_SYSTEM_CFLAGS=0
"$fpm" build -C "$tmp/project"
test -f "$TEST_PKG_CONFIG_LOG"
