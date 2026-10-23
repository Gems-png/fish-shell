#!/usr/bin/env python3
import os
import shlex

from pexpect_helper import SpawnedProc, control

sp = SpawnedProc()
send, sendline, sleep, expect_prompt, expect_re, expect_str = (
    sp.send,
    sp.sendline,
    sp.sleep,
    sp.expect_prompt,
    sp.expect_re,
    sp.expect_str,
)

capture = os.path.join(os.environ["TMPDIR"], "explain-buffer.txt")


def captured():
    with open(capture, encoding="utf-8") as f:
        return f.read()


expect_prompt()

# A stub client that records the user prompt instead of calling the network.
sendline("function explain_test_client")
sendline("    argparse system= -- $argv; or return 2")
sendline(f"    read -z input; printf '%s' $input >{shlex.quote(capture)}")
sendline("    echo MOCK ANSWER")
sendline("end")
expect_prompt()
sendline("set -gx GLM_CLIENT explain_test_client")
expect_prompt()

# Ask about the buffer being typed, as a key binding would.
sendline(r"bind \cy 'explain --buffer --no-save'")
expect_prompt()
send("echo from-buffer")
sleep(0.1)
send(control("y"))
expect_str("MOCK ANSWER")
assert "echo from-buffer" in captured(), captured()
# Submit the line that was being typed now that the binding has finished.
sendline("")
expect_prompt("from-buffer")

# --command takes precedence and does not read the buffer.
sendline("explain --no-save --command 'echo explicit'")
expect_prompt("MOCK ANSWER")
assert "echo explicit" in captured(), captured()

# With no arguments and an empty buffer, explain falls back to history.
sendline("echo prior-command")
expect_prompt("prior-command")
sendline("explain --no-save")
expect_prompt("MOCK ANSWER")
assert "echo prior-command" in captured(), captured()

# check captures the previous command and its exit status.
sendline("false")
expect_prompt()
sendline("check --no-save")
expect_prompt("MOCK ANSWER")
text = captured()
assert "false" in text, text
assert "退出状态（$status）：1" in text, text
