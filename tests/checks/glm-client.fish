#RUN: %fish %s
#REQUIRES: command -v python3

set -l client (path resolve -- (status dirname)/../../share/tools/explain/glm_client.py)

# Missing API key.
set -e GLM_API_KEY
python3 -I $client --system=test </dev/null
# CHECKERR: glm_client: GLM_API_KEY is not set; set it with `set -Ux GLM_API_KEY <key>`
echo $status
# CHECK: 2

# Unreachable endpoint: this must fail without a traceback.
set -gx GLM_API_KEY dummy-key-for-test
set -gx GLM_API_BASE http://127.0.0.1:1/v1/chat/completions
set -gx GLM_TIMEOUT 1
python3 -I $client --system=test </dev/null
# CHECKERR: glm_client: network error: {{.*}}
echo $status
# CHECK: 3

# Plain http is only allowed for localhost.
set -gx GLM_API_BASE http://example.com/v1/chat/completions
python3 -I $client --system=test </dev/null
# CHECKERR: glm_client: GLM_API_BASE must use https:// (http:// is only allowed for localhost)
echo $status
# CHECK: 2

# Credentials must not be embedded in the URL.
set -gx GLM_API_BASE https://user:pass@example.com/v1/chat/completions
python3 -I $client --system=test </dev/null
# CHECKERR: glm_client: GLM_API_BASE must not contain a username or password
echo $status
# CHECK: 2
