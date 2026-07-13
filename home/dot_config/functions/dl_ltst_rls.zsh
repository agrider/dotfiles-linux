# Download the latest release asset from a supported release provider. By default this only downloads; extraction and chmod are opt-in.
dl_ltst_rls() {
  emulate -L zsh
  setopt localoptions pipefail

  local provider=github
  local repo=
  local host=
  local output=
  local output_dir=.
  local asset_name=
  local asset_url=
  local asset_record=
  local assets_json=
  local release_json=
  local target=
  local api_url=
  local filter_text=
  local arch_text=
  local ext_filter=
  local project_id=
  local machine=
  local kernel=
  local explicit_arch=false
  local explicit_ext=false
  local list_assets=0
  local cmd
  local -a arch_filters curl_args filters
  local extract_asset=0
  local chmod_executable=0
  local remove_archive=0
  local force=0
  local dry_run=0
  local print_url=0

  local usage='Usage: dl_ltst_rls [options] owner/repo

Options:
  -p, --provider NAME     Release provider. Currently: github, gitlab.
      --host URL          Provider host. Defaults to GitHub API or gitlab.com.
  -r, --repo OWNER/REPO   Repository name. May also be passed positionally.
  -m, --match TEXT        Require asset name to contain TEXT. Repeatable.
  -a, --arch TEXT         Require asset name to contain this architecture text.
  -e, --ext TEXT          Require asset name to contain this extension text.
  -o, --output FILE       Write the download to FILE.
  -d, --dir DIR           Download into DIR when --output is relative or omitted.
      --extract           Extract the downloaded archive after download.
      --remove-archive    Remove the downloaded archive after extraction.
      --chmod-executable  Mark the downloaded file executable after download.
  -f, --force             Overwrite an existing target file.
      --list-assets       Print available asset names and whether they are source archives.
      --print-url         Print the selected asset URL.
      --dry-run           Resolve the asset and print what would be downloaded.
  -h, --help              Show this help.'

  while (( $# )); do
    case "$1" in
      -p|--provider)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        provider="${2:-}"
        shift 2
        ;;
      --host)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        host="${2%/}"
        shift 2
        ;;
      -r|--repo)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        repo="${2:-}"
        shift 2
        ;;
      -m|--match|--contains)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        filters+=("${2:-}")
        shift 2
        ;;
      -a|--arch)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        arch_filters+=("${2:-}")
        explicit_arch=true
        shift 2
        ;;
      -e|--ext)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        ext_filter="${2:-}"
        explicit_ext=true
        shift 2
        ;;
      -o|--output)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        output="${2:-}"
        shift 2
        ;;
      -d|--dir|--output-dir)
        if (( $# < 2 )); then
          print -ru2 -- "dl_ltst_rls: $1 requires a value"
          return 2
        fi
        output_dir="${2:-}"
        shift 2
        ;;
      --extract)
        extract_asset=1
        shift
        ;;
      --remove-archive)
        remove_archive=1
        shift
        ;;
      --chmod-executable)
        chmod_executable=1
        shift
        ;;
      -f|--force)
        force=1
        shift
        ;;
      --list-assets)
        list_assets=1
        shift
        ;;
      --print-url)
        print_url=1
        shift
        ;;
      --dry-run)
        dry_run=1
        shift
        ;;
      -h|--help)
        print -r -- "$usage"
        return
        ;;
      --)
        shift
        break
        ;;
      -*)
        print -ru2 -- "dl_ltst_rls: unknown option: $1"
        return 2
        ;;
      *)
        if [[ -z "$repo" ]]; then
          repo="$1"
          shift
        else
          print -ru2 -- "dl_ltst_rls: unexpected argument: $1"
          return 2
        fi
        ;;
    esac
  done

  if (( $# )); then
    if [[ -z "$repo" ]]; then
      repo="$1"
      shift
    fi
    if (( $# )); then
      print -ru2 -- "dl_ltst_rls: unexpected argument: $1"
      return 2
    fi
  fi

  if [[ -z "$repo" ]]; then
    print -ru2 -- "$usage"
    return 2
  fi

  for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      print -ru2 -- "dl_ltst_rls: missing required command: $cmd"
      return 127
    fi
  done

  if [[ "$explicit_arch" == false ]]; then
    machine="$(command uname -m 2>/dev/null)"
    machine="${machine:l}"
    kernel="$(command uname -s 2>/dev/null)"
    kernel="${kernel:l}"
    [[ -z "$kernel" ]] && kernel=unknown

    case "$machine" in
      x86_64|amd64)
        arch_filters=(
          x86_64-unknown-${kernel}-gnu x86_64-unknown-${kernel}-musl
          x86_64-${kernel}-gnu x86_64-${kernel}-musl
          x86_64-${kernel} ${kernel}-x86_64 x86_64
          amd64-${kernel} ${kernel}-amd64 amd64
          x64-${kernel} ${kernel}-x64 x64
          64bit 64-bit
        )
        ;;
      aarch64|arm64)
        arch_filters=(
          aarch64-unknown-${kernel}-gnu aarch64-unknown-${kernel}-musl
          aarch64-${kernel}-gnu aarch64-${kernel}-musl
          aarch64-${kernel} ${kernel}-aarch64 aarch64
          arm64-${kernel} ${kernel}-arm64 arm64
        )
        ;;
      armv7l|armv7*)
        arch_filters=(
          armv7-unknown-${kernel}-gnueabihf armv7-${kernel}-gnueabihf
          armv7-${kernel} ${kernel}-armv7 armv7 armhf
        )
        ;;
      armv6l|armv6*)
        arch_filters=(
          armv6-unknown-${kernel}-gnueabihf armv6-${kernel}-gnueabihf
          armv6-${kernel} ${kernel}-armv6 armv6
        )
        ;;
      i386|i486|i586|i686|x86)
        arch_filters=(
          i686-unknown-${kernel}-gnu i686-${kernel}-gnu
          i686-${kernel} ${kernel}-i686 i686 i386 x86 32bit 32-bit
        )
        ;;
      riscv64)
        arch_filters=(
          riscv64-unknown-${kernel}-gnu riscv64-${kernel}-gnu
          riscv64-${kernel} ${kernel}-riscv64 riscv64
        )
        ;;
      *)
        [[ -n "$machine" ]] && arch_filters=("$machine")
        ;;
    esac

    case "$kernel" in
      linux)
        arch_filters+=(linux-gnu linux-musl linux)
        ;;
      darwin)
        arch_filters+=(apple-darwin darwin macos osx)
        ;;
    esac
  fi

  arch_text="${(F)arch_filters}"
  case "$provider" in
    github|gh)
      provider=github
      host="${host:-https://api.github.com}"
      api_url="${host%/}/repos/$repo/releases/latest"
      curl_args=(-fsSL -H 'Accept: application/vnd.github+json')
      [[ -n "${GITHUB_TOKEN:-}" ]] && curl_args+=(-H "Authorization: Bearer $GITHUB_TOKEN")
      ;;
    gitlab|gl)
      provider=gitlab
      host="${host:-https://gitlab.com}"
      project_id="$(command jq -nr --arg project "$repo" '$project | @uri')" || return
      api_url="${host%/}/api/v4/projects/$project_id/releases/permalink/latest"
      curl_args=(-fsSL)
      if [[ -n "${GITLAB_TOKEN:-${PRIVATE_TOKEN:-}}" ]]; then
        curl_args+=(-H "PRIVATE-TOKEN: ${GITLAB_TOKEN:-$PRIVATE_TOKEN}")
      fi
      ;;
    *)
      print -ru2 -- "dl_ltst_rls: unsupported provider: $provider"
      return 2
      ;;
  esac

  if (( extract_asset )) && (( ! $+functions[extract] )); then
    print -ru2 -- "dl_ltst_rls: --extract requires the extract function to be loaded"
    return 127
  fi

  release_json="$(command curl "${curl_args[@]}" "$api_url")" || return

  case "$provider" in
    github)
      assets_json="$(
        print -r -- "$release_json" |
          command jq -c '
            [
              (.assets // [] | map({
                name: .name,
                url: .browser_download_url,
                source: false
              })),
              (if .tarball_url then [{
                name: ((.tag_name // "source") + ".tar.gz"),
                url: .tarball_url,
                source: true
              }] else [] end),
              (if .zipball_url then [{
                name: ((.tag_name // "source") + ".zip"),
                url: .zipball_url,
                source: true
              }] else [] end)
            ] | add
          '
      )" || return
      ;;
    gitlab)
      assets_json="$(
        print -r -- "$release_json" |
          command jq -c '
            [
              (.assets.links // [] | map({
                name: (.name // ((.direct_asset_path // .url) | split("/")[-1])),
                url: (.direct_asset_url // .url),
                source: false
              })),
              (.assets.sources // [] | map({
                name: (.url | split("/")[-1]),
                url: .url,
                source: true
              }))
            ] | add
          '
      )" || return
      ;;
  esac

  if (( list_assets )); then
    print -r -- "$assets_json" |
      command jq -r '.[] | [.name, (if .source then "source" else "asset" end)] | @tsv'
    return
  fi

  filter_text="${(F)filters}"
  asset_record="$(
    print -r -- "$assets_json" |
      command jq -r \
        --arg filters "$filter_text" \
        --arg arch_filters "$arch_text" \
        --arg ext_filter "$ext_filter" \
        --argjson require_arch "$explicit_arch" \
        --argjson require_ext "$explicit_ext" '
        def pieces($value): $value | split("\n") | map(select(. != "") | ascii_downcase);
        def asset_name: (.name // "") | ascii_downcase;
        def contains_part($part): asset_name | contains($part);
        def known_arch:
          "(^|[-_.])(x86_64|amd64|x64|aarch64|arm64|armv[0-9]+|armhf|i[3-6]86|x86|riscv64)([-_.]|$)";
        def archive_ext:
          "\\.(tar\\.gz|tgz|tar\\.xz|txz|tar\\.bz2|tbz2|tar|zip|gz|xz|bz2|7z)$";
        def package_ext:
          "\\.(deb|rpm|apk|pkg|msi|dmg|appimage)$";
        def support_file:
          "(^|[-_.])(sha256|sha512|sha1|checksums?|sbom)([-_.]|$)|\\.(sig|asc|minisig|pem|json|spdx)$";
        def arch_rank($arches):
          ([range(0; ($arches | length)) as $i | select(contains_part($arches[$i])) | $i][0]) as $rank |
          if $rank != null then $rank
          elif asset_name | test("(^|[-_.])(universal|portable|all|any)([-_.]|$)") then 40
          elif asset_name | test(known_arch) then 600
          else 50
          end;
        def kind_rank:
          if .source then 900
          elif asset_name | test(support_file) then 950
          elif ((asset_name | test(archive_ext) | not) and (asset_name | test(package_ext) | not)) then 0
          elif asset_name | test(package_ext) then 10
          elif asset_name | test(archive_ext) then 20
          else 30
          end;

        (pieces($filters)) as $filters |
        (pieces($arch_filters)) as $arches |
        ($ext_filter | ascii_downcase) as $ext |
        map(select(all($filters[]; contains_part(.)))) |
        if $require_arch then map(select(any($arches[]; contains_part(.)))) else . end |
        if $require_ext then map(select(asset_name | contains($ext))) else . end |
        map(. + {
          score: ((arch_rank($arches) * 1000) + kind_rank),
          arch_score: arch_rank($arches),
          kind_score: kind_rank
        }) |
        sort_by(.score, (.name | ascii_downcase)) |
        .[0] |
        if . == null then empty else [.name, .url] | @tsv end
      '
  )" || return

  if [[ -z "$asset_record" ]]; then
    print -ru2 -- "dl_ltst_rls: no matching release asset found for $provider:$repo"
    return 1
  fi

  asset_name="${asset_record%%$'\t'*}"
  asset_url="${asset_record#*$'\t'}"
  target="${output:-$asset_name}"
  [[ "$target" = /* ]] || target="$output_dir/$target"

  if (( print_url || dry_run )); then
    print -r -- "$asset_url"
  fi

  if (( dry_run )); then
    print -r -- "$target"
    return
  fi

  if [[ -e "$target" && $force -eq 0 ]]; then
    print -ru2 -- "dl_ltst_rls: target exists, pass --force to overwrite: $target"
    return 1
  fi

  command mkdir -p -- "${target:h}" || return
  command curl -fL --retry 3 --retry-delay 1 -o "$target" "$asset_url" || return

  (( chmod_executable )) && command chmod +x -- "$target"
  if (( extract_asset )); then
    extract "$target" || return
    (( remove_archive )) && command rm -- "$target"
  fi
}
