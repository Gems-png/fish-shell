#RUN: %fish %s

set -gx GLM_CLIENT fish_test_glm_client

# Explicit command and status; no report.
check --command false --status 1 --no-save
# CHECK: MOCK ANSWER

string match -q -- '*- 退出状态*：1*' <$TMPDIR/mock-user.txt
echo $status
# CHECK: 0

string match -q -- '*- 管道状态*：1*' <$TMPDIR/mock-user.txt
echo $status
# CHECK: 0

string match -q -- '*- 终止信号：无*' <$TMPDIR/mock-user.txt
echo $status
# CHECK: 0

# A report is written on request and contains the status fields.
check --save $TMPDIR/check.md --command false --status 1
# CHECK: MOCK ANSWER
# CHECKERR: Saved to {{.*}}check.md

string match -q -- '*- 退出状态: 1*' <$TMPDIR/check.md
echo $status
# CHECK: 0

string match -q -- '*- 管道状态: 1*' <$TMPDIR/check.md
echo $status
# CHECK: 0

string match -q -- '*## 模型回答*' <$TMPDIR/check.md
echo $status
# CHECK: 0

# Status 0 is accepted.
check --command true --status 0 --no-save
# CHECK: MOCK ANSWER

# A status above 128 is reported as the corresponding signal.
check --command 'sleep 100' --status 143 --no-save
# CHECK: MOCK ANSWER

string match -q -- '*- 终止信号：SIGTERM (15)*' <$TMPDIR/mock-user.txt
echo $status
# CHECK: 0

# Invalid arguments.
check --command false --status abc
# CHECKERR: check: --status must be an integer, got: 'abc'

check foo
# CHECKERR: check: unexpected argument: foo
# CHECKERR: Usage: check {{.*}}

# A failing client propagates its status.
check --command 'FAIL please' --status 1 --no-save
# CHECKERR: mock client: simulated failure
