# Sourced by the development container, for interactive shells and script commands.
source /opt/ros/jazzy/setup.bash || return 1
source /home/ubuntu/autolife-v3/lib/ros/local_setup.bash || return 1
export XDG_CACHE_HOME="$HOME/.cache"
mkdir -p "$ROS_LOG_DIR" "$XDG_CACHE_HOME" || return 1
if [[ $DEV_MODE == flow || $DEV_MODE == ai-flow ]]; then
    export AUTOLIFE_FLOW_ASSET_DIR=/home/ubuntu/autolife-v3/components/flow/assets
    export AUTOLIFE_FLOW_ROOT=/work/.home/flow
    mkdir -p "$AUTOLIFE_FLOW_ROOT" || return 1
fi
dev_python=/home/ubuntu/autolife-v3/env
if [[ $DEV_MODE == ai || $DEV_MODE == ai-flow ]]; then
    dev_python=/home/ubuntu/miniconda3/envs/capsule_env_v3
    source "$dev_python/capsule_env.sh" || return 1
    export LD_LIBRARY_PATH="$dev_python/lib:$dev_python/lib/python3.12/site-packages/torch/lib:${LD_LIBRARY_PATH:-}"
    export PYTHONPATH="/opt/autolife/ai/lib/python3.12/site-packages:$AUTOLIFE_AI_PROVIDER_PATH:${PYTHONPATH:-}"
    if [[ $DEV_MODE == ai-flow ]]; then
        export PYTHONPATH="/extras:$PYTHONPATH"
    fi
    export PYTHONUSERBASE=/opt/autolife/ai/capsule-site
    unset PYTHONNOUSERSITE
    export MPLCONFIGDIR="$XDG_CACHE_HOME/matplotlib"
fi
export PATH="$dev_python/bin:$PATH"
# Keep existing add-on packages with their original Python interpreter/image.
venv_mode=$DEV_MODE
case "$DEV_MODE" in
    flow) venv_mode=ros ;;
    ai-flow) venv_mode=ai ;;
esac
dev_env="/work/.venvs/$venv_mode-$DEV_IMAGE"
# Extra pip packages live in the workspace, isolated by mode and image version.
dev-venv() {
    # Two terminals may open a new image at once. Build only under the final
    # prefix (venv scripts contain absolute paths) and serialize initialization.
    mkdir -p /work/.venvs || return 1
    (
        flock -x 9 || exit 1
        if [[ ! -f $dev_env/.robot-dev-ready ]]; then
            if [[ ! -f $dev_env/bin/activate ]] || ! "$dev_env/bin/python" -m pip --version >/dev/null 2>&1; then
                "$dev_python/bin/python" -m venv --system-site-packages "$dev_env" || exit 1
            fi
            touch "$dev_env/.robot-dev-ready"
        fi
    ) 9>>"$dev_env.lock" || return 1
    source "$dev_env/bin/activate"
}
if [[ ${DEV_BASE_PYTHON:-0} != 1 ]]; then
    dev-venv || return 1
fi
if [[ $- == *i* ]]; then
    if [[ -r $HOME/.bashrc ]]; then
        source "$HOME/.bashrc"
    else
        source /robot-dev/interactive.bash
    fi
    PS1="(${ROBOT_ID:-robot}-$DEV_MODE) \w \\$ "
fi
