mesa_cache=/var/cache/magicdesk/mesa/ccache
mesa_cache_environment() {
    export CCACHE_DIR="$mesa_cache" CCACHE_BASEDIR="$1"
    export CCACHE_COMPILERCHECK=content CCACHE_MAXSIZE=1G
}
