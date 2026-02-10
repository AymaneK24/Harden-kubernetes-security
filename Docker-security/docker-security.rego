package main

############################################################
# 1. Do NOT store secrets in ENV variables
############################################################

secrets_env := [
    "passwd",
    "password",
    "pass",
    # "pwd" intentionally excluded
    "secret",
    "key",
    "access",
    "api_key",
    "apikey",
    "token",
    "tkn"
]

deny contains msg if {
    some i
    input[i].Cmd == "env"

    values := input[i].Value
    secrets_env[s]
    some v
    contains(lower(values[v]), secrets_env[s])

    msg := sprintf(
        "Line %d: Potential secret found in ENV key: %s",
        [i, values]
    )
}

############################################################
# 2. Only use trusted base images (no custom namespaces)
############################################################

deny contains msg if {
    some i
    input[i].Cmd == "from"

    repo := split(input[i].Value[0], "/")
    count(repo) > 1

    msg := sprintf(
        "Line %d: Use trusted/official base images only",
        [i]
    )
}

############################################################
# 3. Do NOT use the 'latest' image tag
############################################################

deny contains msg if {
    some i
    input[i].Cmd == "from"

    parts := split(input[i].Value[0], ":")
    count(parts) > 1
    contains(lower(parts[1]), "latest")

    msg := sprintf(
        "Line %d: Do not use the 'latest' tag for base images",
        [i]
    )
}

############################################################
# 4. Avoid curl | bash patterns
############################################################

deny contains msg if {
    some i
    input[i].Cmd == "run"

    command := concat(" ", input[i].Value)
    matches := regex.find_n("(curl|wget)[^|^>]*[|>]", lower(command), -1)
    count(matches) > 0

    msg := sprintf(
        "Line %d: Avoid curl | bash or wget | sh patterns",
        [i]
    )
}

############################################################
# 5. Do NOT upgrade system packages
############################################################

upgrade_commands := [
    "apk upgrade",
    "apt-get upgrade",
    "dist-upgrade"
]

deny contains msg if {
    some i
    input[i].Cmd == "run"

    command := concat(" ", input[i].Value)
    upgrade_commands[u]
    contains(lower(command), lower(upgrade_commands[u]))

    msg := sprintf(
        "Line %d: Do not upgrade system packages",
        [i]
    )
}

############################################################
# 6. Use COPY instead of ADD
############################################################

deny contains msg if {
    some i
    input[i].Cmd == "add"

    msg := sprintf(
        "Line %d: Use COPY instead of ADD",
        [i]
    )
}

############################################################
# 7. DO NOT run as root — USER must be declared
############################################################

any_user if {
    some i
    input[i].Cmd == "user"
}

deny contains msg if {
    not any_user

    msg := "Do not run as root: Dockerfile must specify USER"
}

############################################################
# 7b. Forbid root users explicitly
############################################################

forbidden_users := [
    "root",
    "toor",
    "0"
]

deny contains msg if {
    users := [
        input[j].Value |
        some j
        input[j].Cmd == "user"
    ]

    count(users) > 0
    lastuser := users[count(users) - 1]

    forbidden_users[u]
    contains(lower(lastuser), forbidden_users[u])

    msg := sprintf(
        "Forbidden USER detected: %s",
        [lastuser]
    )
}

############################################################
# 8. Do not use sudo
############################################################

deny contains msg if {
    some i
    input[i].Cmd == "run"

    command := concat(" ", input[i].Value)
    contains(lower(command), "sudo")

    msg := sprintf(
        "Line %d: Do not use the sudo command",
        [i]
    )
}

############################################################
# 9. Enforce multi-stage builds
############################################################

default multi_stage := false

multi_stage := true if {
    some i
    input[i].Cmd == "copy"

    flags := concat(" ", input[i].Flags)
    contains(lower(flags), "--from=")
}

deny contains msg if {
    multi_stage == false

    msg := "Dockerfile must use multi-stage builds"
}
