#!/usr/bin/env bash
# Publish the jOOQ artifacts Furrify consumes straight into the Furrify repo's
# vendored m2 directory (vendor/jooq-m2), so kotlin-ktor builds (including its
# Docker build) need no remote repository.
#
# Only the modules Furrify actually uses are published — not the whole jOOQ
# distribution: jooq, jooq-meta, jooq-codegen, jooq-kotlin,
# jooq-kotlin-coroutines, jooq-kotlinx-serialization, jooq-postgres-extensions,
# the jooq-codegen-gradle plugin (+ marker) and the jooq-parent pom.
#
# Usage:
#   ./publish-to-furrify.sh
#   FFY_REPO=/path/to/kotlin-ktor ./publish-to-furrify.sh
#
# Environment overrides:
#   FFY_REPO       Furrify checkout (default: the kotlin-ktor dir next to this fork)
#   JOOCQ_REVISION jOOQ version to publish (default: 3.21.8.1)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FFY_REPO="${FFY_REPO:-$(cd "$SCRIPT_DIR/../kotlin-ktor" && pwd)}"
TARGET="$FFY_REPO/vendor/jooq-m2"
REVISION="${JOOCQ_REVISION:-3.21.8.1}"

if [ ! -d "$FFY_REPO" ]; then
    echo "Furrify repo not found at '$FFY_REPO' — set FFY_REPO" >&2
    exit 1
fi

# jOOQ compiles with --release 25
if command -v /usr/libexec/java_home >/dev/null 2>&1; then
    export JAVA_HOME="$(/usr/libexec/java_home -v 25)"
fi
echo "Using JAVA_HOME=$JAVA_HOME"

MODULES="jOOQ,jOOQ-meta,jOOQ-codegen,jOOQ-kotlin,jOOQ-kotlin-coroutines,jOOQ-kotlinx-serialization,jOOQ-postgres-extensions"

# install (so jOOQ-codegen-gradle can resolve jooq-codegen from mavenLocal)
# plus deploy to the file-based repo inside the Furrify checkout.
mvn -pl "$MODULES" -am clean install deploy \
    -DskipTests \
    -Drevision="$REVISION" \
    -DaltDeploymentRepository="furrify::file://$TARGET" \
    -Dmaven.source.skip=true \
    -Dmaven.javadoc.skip=true

# Gradle plugin + marker artifact
GRADLE_CMD="./gradlew"
[ -f jOOQ-codegen-gradle/gradle/wrapper/gradle-wrapper.jar ] || GRADLE_CMD="$(command -v gradle)"
(cd jOOQ-codegen-gradle && "$GRADLE_CMD" publishAllPublicationsToFurrifyRepository -PfurrifyRepo="file://$TARGET")

# Pure jars only — drop the attached sources/javadoc extras and their checksums
find "$TARGET" \( -name "*-javadoc.jar*" -o -name "*-sources.jar*" \) -delete

echo
echo "Published jOOQ $REVISION to $TARGET"
echo "Next: commit '$(realpath --relative-to="$FFY_REPO" "$TARGET")' inside $FFY_REPO"
