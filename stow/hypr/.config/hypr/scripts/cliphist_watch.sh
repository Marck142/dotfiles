#!/bin/bash
cliphist store
pkill -RTMIN+7 waybar 2>/dev/null || true
