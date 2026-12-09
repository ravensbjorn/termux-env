set -g fish_greeting ""

if status is-interactive
    echo -e "\033[1;36mᛟ RAVENSBJORN // INTELLIGENT SPEED\033[0m"
    if command -q starship
        # starship init fish | source
    end
end

alias v="nvim"
alias vi="nvim"
alias gs="git status -sb"
alias gp="git pull --rebase"

# Pull latest updates across all ravensbjorn repositories cleanly
function sync-all
    for repo in ~/ravensbjorn ~/nvim-config ~/intelligent-speed-labs ~/python-automation-labs ~/termux-env
        if test -d "$repo/.git"
            echo "Syncing "(basename $repo)"..."
            git -C $repo pull --rebase --autostash
        end
    end
end
