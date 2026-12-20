#!/usr/bin/env bash
#
# Build and test the site content
#
# Requirement: html-proofer, jekyll
#
# Usage: See help information

set -eu

SITE_DIR="_site"

_config="_config.yml"

help() {
  echo "Build and test the site content"
  echo
  echo "Usage:"
  echo
  echo "   bash $0 [options]"
  echo
  echo "Options:"
  echo "     -b, --baseurl <path>  Build into _site<path> and check it there. CI passes the Pages base_path."
  echo "                           Defaults to baseurl in $_config, which it must match."
  echo "         --e2e             Then run the browser tests in tools/e2e against the build."
  echo "                           Needs 'npm ci && npx playwright install chromium' once."
  echo "     -h, --help            Print this information."
}

read_baseurl() {
  _baseurl="$(grep '^baseurl:' "$_config" | sed "s/.*: *//;s/['\"]//g;s/#.*//")"
}

main() {
  ruby tools/check-content.rb
  ruby tools/check-scripts.rb
  bundle exec ruby tools/check-doc-links.rb

  # clean up
  if [[ -d $SITE_DIR ]]; then
    rm -rf "$SITE_DIR"
  fi

  if [[ -z ${_baseurl+x} ]]; then
    read_baseurl
  fi

  # build
  JEKYLL_ENV=production bundle exec jekyll b \
    -d "$SITE_DIR$_baseurl"

  ruby tools/check-i18n.rb "$SITE_DIR$_baseurl"
  ruby tools/check-seo.rb "$SITE_DIR$_baseurl"
  ruby tools/indexnow.rb --check "$SITE_DIR$_baseurl"
  bundle exec ruby tools/check-asset-version.rb

  # test
  bundle exec htmlproofer "$SITE_DIR" \
    --disable-external \
    --ignore-urls "/^http:\/\/127.0.0.1/,/^http:\/\/0.0.0.0/,/^http:\/\/localhost/"

  if [[ -n ${_e2e:-} ]]; then
    SITE_BASEURL="$_baseurl" npm run test:e2e
  fi
}

while (($#)); do
  opt="$1"
  case $opt in
  -b | --baseurl)
    if (($# < 2)); then
      help
      exit 1
    fi
    _baseurl="$2"
    shift 2
    ;;
  --e2e)
    _e2e=1
    shift
    ;;
  -h | --help)
    help
    exit 0
    ;;
  *)
    # unknown option
    help
    exit 1
    ;;
  esac
done

main
