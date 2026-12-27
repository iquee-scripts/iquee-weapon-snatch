-- Server only: players cannot read this file
ServerConfig = {}

ServerConfig.Webhook = ''     -- Discord webhook for snatch logs. Empty = console only

-- Extra rule for your server, e.g. jobs, duty or events. Return false to refuse, plus an optional message for the attacker.
-- weapon = hash of the weapon the victim is holding
function ServerConfig.CanSnatch(attacker, victim, weapon)
    return true
end
