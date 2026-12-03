#!/bin/sh
# Starts evrmored with a configuration written from the environment at each start.
#
# The settings the container depends on (network, ports, binds, RPC credentials and the
# indexes EvrLight reads) go into evrmore.conf, which is rewritten every time. Everything
# else belongs in user.conf, which is created once with a few defaults and then left alone.
#
# user.conf is appended to the generated file rather than pulled in with includeconf.
# includeconf arrived in Bitcoin Core 0.17 and this codebase predates it; an unknown
# setting is ignored silently, so relying on it would lose the user's settings without
# saying so. Appending works whatever the version.
set -eu

DATA="${EVRMORE_DATA:-/data/evrmore}"
NETWORK="${EVRMORE_NETWORK:-test}"

case "${NETWORK}" in
    main)    DEFAULT_P2P=8820;  DEFAULT_RPC=8819 ;;
    test)    DEFAULT_P2P=18820; DEFAULT_RPC=18819 ;;
    regtest) DEFAULT_P2P=18444; DEFAULT_RPC=18443 ;;
    *) echo "EVRMORE_NETWORK must be main, test or regtest, not ${NETWORK}" >&2; exit 1 ;;
esac

P2P_PORT="${P2P_PORT:-${DEFAULT_P2P}}"
RPC_PORT="${RPC_PORT:-${DEFAULT_RPC}}"

: "${RPC_USER:?RPC_USER is not set}"
: "${RPC_PASS:?RPC_PASS is not set}"

mkdir -p "${DATA}"

if [ ! -f "${DATA}/user.conf" ]; then
    cat > "${DATA}/user.conf" <<'END'
# Your own settings. The container writes evrmore.conf at each start and appends this
# file to the end of it; do not repeat the chain, port, bind, rpc* or *index settings
# here, and do not turn the indexes off: the apps that use this node need them.

# Memory for the UTXO cache, in MiB. Raise it on a machine with more memory to sync faster.
dbcache=1000
END
fi

umask 077
conf="${DATA}/evrmore.conf"
{
    echo "# Written by the container at each start. Changes here are lost; use user.conf."
    case "${NETWORK}" in
        test)    echo "testnet=1" ;;
        regtest) echo "regtest=1" ;;
    esac
    echo "server=1"
    echo "printtoconsole=1"
    echo "listen=1"
    # Ports are set outright rather than through a [section]: configuration sections
    # also arrived in 0.17, and a section this node does not understand would leave it
    # listening on the default ports instead.
    echo "port=${P2P_PORT}"
    echo "bind=0.0.0.0:${P2P_PORT}"
    echo "rpcport=${RPC_PORT}"
    echo "rpcbind=0.0.0.0"
    echo "rpcallowip=127.0.0.1"
    if [ -n "${RPC_ALLOW:-}" ]; then echo "rpcallowip=${RPC_ALLOW}"; fi
    echo "rpcuser=${RPC_USER}"
    echo "rpcpassword=${RPC_PASS}"
    echo
    echo "# The indexes EvrLight reads. Turning one off later means reindexing the chain."
    echo "txindex=1"
    echo "addressindex=1"
    echo "assetindex=1"
    echo "spentindex=1"
    echo
    echo "# --- From user.conf ---"
    cat "${DATA}/user.conf"
} > "${conf}"

# evrmored handles SIGTERM itself and flushes its databases; tini passes the signal on
exec evrmored -datadir="${DATA}" -conf="${conf}" "$@"
