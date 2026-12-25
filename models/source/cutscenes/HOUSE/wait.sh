#!/bin/bash
# wait.sh file [seconds]
sleep 3; for i in $(seq ${2:-110}); do [ -e "$1" ] && break; sleep 1; done; ls -la "$1" 2>/dev/null
