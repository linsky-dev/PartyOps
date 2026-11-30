#!/usr/bin/env bash
# Run exclusively inside a disposable QA guest, never on a user's system.
set -euo pipefail
case "${1:-}" in fresh|upgrade) scenario="$1";; *) exit 2;; esac
[[ "$(id -u)" = 0 && "$(uname -m)" = aarch64 ]]
[[ -f /var/lib/cloud/data/instance-id && "$(cat /var/lib/cloud/data/instance-id)" = partyops-kylin-qa-* ]]
[[ "$(getconf GNU_LIBC_VERSION)" = "glibc 2.23" ]]
[[ "$(cat /proc/1/comm)" = systemd ]]
cd /tmp/partyops-qa
export DEBIAN_FRONTEND=noninteractive
capture() {
    local rc=$?
    trap - EXIT
    set +e
    echo "GUEST_EXIT=$rc"
    dpkg-query -W partyops
    dpkg --audit
    systemctl status partyops.service partyops-updater.service partyops-install-verify.service --no-pager -l
    journalctl -b -u partyops.service -u partyops-updater.service -u partyops-install-verify.service --no-pager -n 200
    for p in /var/log/partyops-package-install.log /var/log/partyops-package-selftest.log /var/lib/partyops/install-verification.json; do
        if [ -f "$p" ]; then echo "===== $p ====="; tail -n 160 "$p"; fi
    done
    exit "$rc"
}
trap capture EXIT
uname -a
cat /etc/os-release
getconf GNU_LIBC_VERSION
dpkg --version | head -n 1
systemctl --version | head -n 1
cat /proc/cpuinfo
grep -Eq '^[0-9a-f]{64}$' candidate.sha
printf '%s  %s\n' "$(cat candidate.sha)" candidate.deb | sha256sum -c -
if [[ "$scenario" = upgrade ]]; then
    printf '%s  %s\n' 17d0e3a3acf060d3c65299c012078435bacc0da3f1f0a909fe3cc997cbbee69c donor.deb | sha256sum -c -
fi
# Never force dependencies or replace system glibc. OS repositories must authenticate.
if ! apt-get update; then
    echo "Original signed apt repository update failed; try official archive URLs."
    sed -i -E 's@https?://(ports\.ubuntu\.com/ubuntu-ports|archive\.ubuntu\.com/ubuntu|security\.ubuntu\.com/ubuntu)@http://old-releases.ubuntu.com/ubuntu@g' /etc/apt/sources.list
    apt-get update
fi
apt-get install -y --no-install-recommends bash systemd util-linux coreutils iproute2 curl xdg-utils policykit-1 desktop-file-utils python3
test "$(getconf GNU_LIBC_VERSION)" = "glibc 2.23"
test "$(cat /proc/1/comm)" = systemd
if dpkg-query -W -f='${Status}' partyops 2>/dev/null | grep -q 'install ok installed'; then
    echo "QA guest not clean"; exit 2
fi
wait_verify() {
    for ((i=0;i<360;i++)); do
        if [ -s /var/lib/partyops/install-verification.json ]; then
            if python3 -c 'import json; x=json.load(open("/var/lib/partyops/install-verification.json")); assert x["version"]=="1.4.6-rc.1" and x["state"]=="passed" and x["result_code"]=="OK"' 2>/dev/null; then
                cat /var/lib/partyops/install-verification.json
                return 0
            fi
            if grep -Eq '"state"[[:space:]]*:[[:space:]]*"failed"' /var/lib/partyops/install-verification.json; then
                cat /var/lib/partyops/install-verification.json
                return 1
            fi
        fi
        sleep 2
    done
    echo "INSTALL_VERIFICATION_TIMEOUT"
    return 1
}
if [ "$scenario" = upgrade ]; then
    # Actual prior-package dpkg transaction, no synthetic file overlay.
    dpkg -i donor.deb
    test "$(dpkg-query -W -f='${Status}' partyops)" = 'install ok installed'
    dpkg-query -W -f='${Version}\n' partyops
    install -d -o partyops -g partyops -m 0750 /var/lib/partyops/qa-preserve
    install -d -o ubuntu -g ubuntu -m 0700 /home/ubuntu/.local/share/partyops-qa-preserve
    python3 - <<'PY'
import sqlite3
p="/var/lib/partyops/qa-preserve/synthetic.sqlite3"
c=sqlite3.connect(p)
c.execute("create table marker (value text not null)")
c.execute("insert into marker values (?)", ("PartyOps synthetic upgrade fixture",))
c.commit()
c.close()
PY
    chown partyops:partyops /var/lib/partyops/qa-preserve/synthetic.sqlite3
    printf '%s\n' 'synthetic personal data fixture' >/home/ubuntu/.local/share/partyops-qa-preserve/marker.txt
    chown ubuntu:ubuntu /home/ubuntu/.local/share/partyops-qa-preserve/marker.txt
    sha256sum /var/lib/partyops/qa-preserve/synthetic.sqlite3 /home/ubuntu/.local/share/partyops-qa-preserve/marker.txt > /tmp/partyops-qa/preserve.sha256
    # A stopped prior host is a valid upgrade case; do not claim running-host upgrade.
    systemctl stop partyops.service
    # Ensure the previous version's asynchronous selftest cannot race the
    # new package, or write a stale result after the candidate is installed.
    systemctl stop partyops-install-verify.service
    test "$(systemctl show -p ActiveState partyops-install-verify.service)" = ActiveState=inactive
    rm -f /var/lib/partyops/install-verification.json
fi
# Preserve old diagnostics and use a real journal cursor, not a wall clock or
# blanket suppression. Include all new unit warnings emitted during unpack.
journalctl -b -u partyops-install-verify.service --no-pager > /tmp/partyops-qa/verify-before-candidate.log
journal_cursor="$(journalctl -b -n 1 --show-cursor --no-pager | sed -n 's/^-- cursor: //p')"
test -n "$journal_cursor"
printf '%s\n' "$journal_cursor" > /tmp/partyops-qa/candidate-journal-cursor.txt
echo CANDIDATE_JOURNAL_BOUNDARY_RECORDED
dpkg -i candidate.deb
test "$(dpkg-query -W -f='${Status}' partyops)" = 'install ok installed'
test "$(dpkg-query -W -f='${Version}' partyops)" = '1.4.6~rc.1'
test -z "$(dpkg --audit)"
echo DPKG_CONFIGURED_PASS
systemctl is-enabled partyops-updater.service
wait_verify
systemctl is-active partyops-updater.service
(cd /opt/partyops && sha256sum -c release-files.sha256 >/tmp/partyops-qa/payload-check.log)
echo INSTALLED_PAYLOAD_HASHES_PASS
if [ "$scenario" = upgrade ]; then
    sha256sum -c preserve.sha256
    python3 - <<'PY'
import sqlite3
c=sqlite3.connect("/var/lib/partyops/qa-preserve/synthetic.sqlite3")
assert c.execute("select value from marker").fetchone()==("PartyOps synthetic upgrade fixture",)
assert c.execute("pragma integrity_check").fetchone()==("ok",)
print("SYNTHETIC_SQLITE_FIXTURE_PASS")
PY
    echo DPKG_RC6_UPGRADE_SENTINELS_PASS
else
    test "$(systemctl show -p Result partyops-install-verify.service)" = Result=success
    systemd-analyze verify /lib/systemd/system/partyops-install-verify.service > /tmp/partyops-qa/verify-current-unit.log 2>&1
    cat /tmp/partyops-qa/verify-current-unit.log
    if grep -Ei 'failed to parse|unknown lvalue|unknown key|unknown assignment' /tmp/partyops-qa/verify-current-unit.log; then exit 2; fi
    echo LEGACY_SYSTEMD_UNIT_PASS
    install -d -o partyops -g partyops -m 0750 /var/lib/partyops/qa-preserve
    printf '%s\n' 'synthetic uninstall retention fixture' >/var/lib/partyops/qa-preserve/marker.txt
    sha256sum /var/lib/partyops/qa-preserve/marker.txt > preserve.sha256
    dpkg -r partyops
    sha256sum -c preserve.sha256
    test ! -e /opt/partyops/partyops
    test -z "$(dpkg --audit)"
    echo DPKG_REMOVE_DATA_RETENTION_PASS
fi
# Check only messages after the exact pre-candidate cursor. Preserve the
# original log and assert that no new unsupported directives are reported.
journalctl -b --after-cursor="$journal_cursor" -u partyops-install-verify.service --no-pager > /tmp/partyops-qa/verify-journal.log
cat /tmp/partyops-qa/verify-journal.log
if grep -Ei 'failed to parse|unknown lvalue|unknown key|unknown assignment' /tmp/partyops-qa/verify-journal.log; then exit 2; fi
# Fresh scenario has already removed the package by this point; the new
# workflow only replays upgrade. Keep the original fresh unit check before removal.
if [ "$scenario" = upgrade ]; then
    test "$(systemctl show -p Result partyops-install-verify.service)" = Result=success
    systemd-analyze verify /lib/systemd/system/partyops-install-verify.service > /tmp/partyops-qa/verify-current-unit.log 2>&1
    cat /tmp/partyops-qa/verify-current-unit.log
    if grep -Ei 'failed to parse|unknown lvalue|unknown key|unknown assignment' /tmp/partyops-qa/verify-current-unit.log; then exit 2; fi
    echo LEGACY_SYSTEMD_UNIT_PASS
fi
echo "LEGACY_UBUNTU_VM_${scenario}_PASS_NOT_NATIVE_KYLIN"
