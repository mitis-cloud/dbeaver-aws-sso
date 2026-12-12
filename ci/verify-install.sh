#!/usr/bin/env bash
set -euo pipefail

site=${1:?Expected a p2 repository URL}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

verify_install() {
    local version=$1 checksum=$2 destination="$work/$1" archive app
    echo "::group::DBeaver $version"
    mkdir "$destination"
    archive="$destination/dbeaver.tar.gz"
    curl --fail --silent --show-error --location --retry 3 "https://github.com/dbeaver/dbeaver/releases/download/$version/dbeaver-ce-$version-linux-x86_64.tar.gz" -o "$archive"
    echo "$checksum  $archive" | sha256sum --check
    tar -xzf "$archive" -C "$destination"
    app="$destination/dbeaver"
    "$app/dbeaver" -nosplash -consoleLog -vm "$app/jre/bin/java" \
      -application org.eclipse.equinox.p2.publisher.FeaturesAndBundlesPublisher \
      -source "$app" -metadataRepository "file:$destination/metadata" \
      -artifactRepository "file:$app" -publishArtifacts -compress
    "$app/dbeaver" -nosplash -consoleLog -vm "$app/jre/bin/java" \
      -application org.eclipse.equinox.p2.director \
      -destination "$app" -bundlepool "$app" -profile DefaultProfile \
      -repository "$site" \
      -installIU cloud.mitis.dbeaver.aws.sso.feature.feature.group
    "$app/dbeaver" -nosplash -consoleLog -vm "$app/jre/bin/java" \
      -application org.eclipse.equinox.p2.director -listInstalledRoots \
      | grep '^cloud.mitis.dbeaver.aws.sso.feature.feature.group/'
    rm -rf "$destination"
    echo "::endgroup::"
}

count=0
while read -r version checksum; do
    if [[ ! $version =~ ^[0-9]+([.][0-9]+){2,3}$ || ! $checksum =~ ^[0-9a-f]{64}$ ]]; then
        echo "::error::Invalid DBeaver version or SHA-256 digest"
        exit 1
    fi
    verify_install "$version" "$checksum" </dev/null
    ((count += 1))
done
if ((count == 0)); then
    echo "::error::No DBeaver releases to verify"
    exit 1
fi
