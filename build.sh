#!/usr/bin/env bash
# Monta a pasta publicada pelo Cloudflare Pages só com os arquivos do site
# (fora ficam schema.sql, supabase/, documentação e demais arquivos internos).
set -euo pipefail
rm -rf dist && mkdir dist
cp -r ./*.html ./*.js ./*.css ./*.webmanifest logo.png icons vendor _headers dist/
