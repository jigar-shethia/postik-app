#!/usr/bin/env bash
set -euo pipefail

# Cross-compile the Postik Swift 6.3 package (PostikAndroidJNI) for Android ABIs
# and stage libPostikAndroidJNI.so + required Swift/NDK runtime .so files into jniLibs.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${SHARED_DIR}/.." && pwd)"

CONFIGURATION="${1:-debug}" # debug | release
ABIS_CSV="${2:-arm64-v8a,x86_64}"
OUT_JNILIBS_DIR="${3:-${REPO_ROOT}/androidApp/build/generated/jniLibs}"
ANDROID_API_LEVEL="${ANDROID_API_LEVEL:-24}"

if [[ "${CONFIGURATION}" != "debug" && "${CONFIGURATION}" != "release" ]]; then
  echo "error: configuration must be 'debug' or 'release' (got '${CONFIGURATION}')" >&2
  exit 1
fi

if [[ -n "${SWIFT_BIN:-}" ]]; then
  SWIFT="${SWIFT_BIN}"
elif [[ -x "${HOME}/.swiftly/bin/swift" ]]; then
  SWIFT="${HOME}/.swiftly/bin/swift"
elif command -v swift >/dev/null 2>&1; then
  SWIFT="$(command -v swift)"
else
  echo "error: swift executable not found. Install Swift 6.3+ via swiftly." >&2
  exit 1
fi

if [[ -n "${SWIFT_ANDROID_SDK_DIR:-}" && -d "${SWIFT_ANDROID_SDK_DIR}" ]]; then
  SDK_DIR="${SWIFT_ANDROID_SDK_DIR}"
else
  SDK_DIR=""
  for candidate in "${HOME}/Library/org.swift.swiftpm/swift-sdks"/swift-*-RELEASE_android.artifactbundle/swift-android \
                   "${HOME}/.swiftpm/swift-sdks"/swift-*-RELEASE_android.artifactbundle/swift-android; do
    if [[ -d "${candidate}" ]]; then
      SDK_DIR="${candidate}"
      break
    fi
  done
fi

if [[ -z "${SDK_DIR}" || ! -d "${SDK_DIR}" ]]; then
  echo "error: Swift Android SDK bundle not found under ~/Library/org.swift.swiftpm/swift-sdks or ~/.swiftpm/swift-sdks" >&2
  exit 1
fi

if [[ -n "${ANDROID_NDK_HOME:-}" && -d "${ANDROID_NDK_HOME}" ]]; then
  NDK_DIR="${ANDROID_NDK_HOME}"
else
  NDK_DIR=""
  ANDROID_SDK_ROOT_FROM_PROPS=""
  if [[ -f "${REPO_ROOT}/local.properties" ]]; then
    ANDROID_SDK_ROOT_FROM_PROPS="$(grep '^sdk.dir=' "${REPO_ROOT}/local.properties" | head -n 1 | cut -d'=' -f2- || true)"
  fi
  for sdk_root in "${ANDROID_SDK_ROOT_FROM_PROPS}" "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "${HOME}/Library/Android/sdk"; do
    if [[ -n "${sdk_root}" && -d "${sdk_root}/ndk" ]]; then
      latest_ndk="$(ls -1 "${sdk_root}/ndk" | sort -V | tail -n 1 || true)"
      if [[ -n "${latest_ndk}" && -d "${sdk_root}/ndk/${latest_ndk}" ]]; then
        NDK_DIR="${sdk_root}/ndk/${latest_ndk}"
        break
      fi
    fi
  done
fi

if [[ -z "${NDK_DIR}" || ! -d "${NDK_DIR}" ]]; then
  echo "error: Android NDK not found. Set ANDROID_NDK_HOME or install NDK under Android SDK." >&2
  exit 1
fi

NDK_SYSROOT_LIB="$(find "${NDK_DIR}/toolchains/llvm/prebuilt" -maxdepth 4 -type d -name "usr" 2>/dev/null | head -n 1)/lib"
if [[ ! -d "${NDK_SYSROOT_LIB}" ]]; then
  echo "error: NDK sysroot lib directory not found under ${NDK_DIR}" >&2
  exit 1
fi

IFS=',' read -r -a ABI_LIST <<< "${ABIS_CSV}"

for abi in "${ABI_LIST[@]}"; do
  abi="$(echo "${abi}" | xargs)"
  case "${abi}" in
    arm64-v8a)
      SWIFT_TRIPLE="aarch64-unknown-linux-android${ANDROID_API_LEVEL}"
      SWIFT_ARCH="aarch64"
      NDK_TRIPLE="aarch64-linux-android"
      ;;
    x86_64)
      SWIFT_TRIPLE="x86_64-unknown-linux-android${ANDROID_API_LEVEL}"
      SWIFT_ARCH="x86_64"
      NDK_TRIPLE="x86_64-linux-android"
      ;;
    armeabi-v7a)
      SWIFT_TRIPLE="armv7-unknown-linux-android${ANDROID_API_LEVEL}"
      SWIFT_ARCH="armv7"
      NDK_TRIPLE="arm-linux-androideabi"
      ;;
    *)
      echo "error: unsupported Android ABI '${abi}'" >&2
      exit 1
      ;;
  esac

  echo "[PostikSwift] Building PostikAndroidJNI for ${abi} (${SWIFT_TRIPLE}, ${CONFIGURATION})..."
  "${SWIFT}" build \
    --package-path "${SHARED_DIR}" \
    --swift-sdk "${SWIFT_TRIPLE}" \
    -c "${CONFIGURATION}" \
    --product PostikAndroidJNI

  BIN_PATH="$("${SWIFT}" build \
    --package-path "${SHARED_DIR}" \
    --swift-sdk "${SWIFT_TRIPLE}" \
    -c "${CONFIGURATION}" \
    --product PostikAndroidJNI \
    --show-bin-path)"

  TARGET_JNI_DIR="${OUT_JNILIBS_DIR}/${abi}"
  rm -rf "${TARGET_JNI_DIR}"
  mkdir -p "${TARGET_JNI_DIR}"

  cp -f "${BIN_PATH}/libPostikAndroidJNI.so" "${TARGET_JNI_DIR}/"

  SWIFT_RUNTIME_DIR="${SDK_DIR}/swift-resources/usr/lib/swift-${SWIFT_ARCH}/android"
  for so_file in "${SWIFT_RUNTIME_DIR}"/*.so; do
    base_name="$(basename "${so_file}")"
    case "${base_name}" in
      libTesting.so|libXCTest.so|lib_Testing*.so)
        continue
        ;;
    esac
    cp -f "${so_file}" "${TARGET_JNI_DIR}/"
  done

  if [[ -f "${NDK_SYSROOT_LIB}/${NDK_TRIPLE}/libc++_shared.so" ]]; then
    cp -f "${NDK_SYSROOT_LIB}/${NDK_TRIPLE}/libc++_shared.so" "${TARGET_JNI_DIR}/"
  else
    echo "error: libc++_shared.so not found at ${NDK_SYSROOT_LIB}/${NDK_TRIPLE}/libc++_shared.so" >&2
    exit 1
  fi

  echo "[PostikSwift] Staged native libraries for ${abi} -> ${TARGET_JNI_DIR}"
done
