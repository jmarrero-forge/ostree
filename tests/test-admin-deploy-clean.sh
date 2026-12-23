#!/bin/bash
#
# Copyright (C) 2015 Colin Walters <walters@verbum.org>
#
# SPDX-License-Identifier: LGPL-2.0+
#
# This library is free software; you can redistribute it and/or
# modify it under the terms of the GNU Lesser General Public
# License as published by the Free Software Foundation; either
# version 2 of the License, or (at your option) any later version.
#
# This library is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
# Lesser General Public License for more details.
#
# You should have received a copy of the GNU Lesser General Public
# License along with this library. If not, see <https://www.gnu.org/licenses/>.

set -euo pipefail

. $(dirname $0)/libtest.sh

# Exports OSTREE_SYSROOT so --sysroot not needed.
setup_os_repository "archive" "syslinux"

echo "1..2"

${CMD_PREFIX} ostree --repo=sysroot/ostree/repo pull-local --remote=testos testos-repo testos/buildmain/x86_64-runtime
rev=$(${CMD_PREFIX} ostree --repo=sysroot/ostree/repo rev-parse testos/buildmain/x86_64-runtime)
export rev
${CMD_PREFIX} ostree admin deploy --karg=root=LABEL=MOO --karg=quiet --os=testos testos:testos/buildmain/x86_64-runtime
${CMD_PREFIX} ostree admin undeploy 0
${CMD_PREFIX} ostree --repo=sysroot/ostree/repo refs > refs.txt
assert_not_file_has_content refs.txt '^ostree/'

echo "ok deploy + undeploy repo prune"

# Two stateroots with the same kernel each have their own copy of it in /boot.
# The second name extends the first, as a stateroot name may contain dashes.
${CMD_PREFIX} ostree admin os-init testos-other
for os in testos testos-other; do
    ${CMD_PREFIX} ostree admin deploy --os=${os} testos:testos/buildmain/x86_64-runtime
done
ls sysroot/boot/ostree > bootdirs.txt
assert_streq "$(wc -l < bootdirs.txt)" 2
bootcsum=$(sed -ne 's/^testos-other-//p' bootdirs.txt)
assert_has_dir sysroot/boot/ostree/testos-${bootcsum}
(cd sysroot/boot/ostree/testos-${bootcsum} && sha256sum *) > kernel-files.txt
assert_file_has_content kernel-files.txt vmlinuz
assert_file_has_content kernel-files.txt initramfs

# Undeploying one of them only removes its own copy
${CMD_PREFIX} ostree admin undeploy 0
assert_streq "$(ls sysroot/boot/ostree)" "testos-${bootcsum}"
(cd sysroot/boot/ostree/testos-${bootcsum} && sha256sum -c) < kernel-files.txt
$(dirname $0)/bootloader-entries-crosscheck.py sysroot syslinux

echo "ok undeploy with kernel shared between stateroots"
