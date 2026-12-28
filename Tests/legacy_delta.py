"""Reproduce the offline experiment. No downloads, execution or system writes."""
import argparse
from hashlib import sha256
from pathlib import Path

BASE = "f2bccde634f21197e2ed5c262227a1b81f46491e27614bf2a95c4b45b87e000c"
RESULT = "504bed11d9609adb3d4e048623afa8fb9f5f955a13c7de3c1a41594b5ff209f1"


def transform(raw):
    if sha256(raw).hexdigest() != BASE:
        raise ValueError("Expected unmodified xzhih/one-key-hidpi at aa4c0b5.")
    lines = raw.decode("utf-8").splitlines(keepends=True)
    # Edit in reverse to preserve original line numbers.
    lines[723:723] = [r'''    if [[ $1 == true ]]; then
        local item
        if (( ${#resolution_array[@]} == 0 )); then
            echo "${langEnterError}" >&2
            exit 1
        fi
        for item in "${resolution_array[@]}"; do
            if ! [[ $item =~ ^[1-9][0-9]{0,4}x[1-9][0-9]{0,4}$ ]]; then
                echo "${langEnterError}" >&2
                exit 1
            fi
        done
    fi

''']
    lines[695:695] = [r'''FFF
    fi
    cat >>"${dpiFile}" <<-\FFF
''']
    lines[691:693] = [r'''    echo '            </array>' >>"${dpiFile}"
    if [[ $mi_manual != true ]]; then
        cat >>"${dpiFile}" <<-\FFF
''']
    lines[680:684] = [r'''        # Mi Monitor on Apple Silicon: let macOS provide fallback modes and default scale.
        if [[ $is_applesilicon == true && "$Vid:$Pid" == "61a9:300c" ]]; then
            mi_manual=true
        fi
        custom_res "$mi_manual"
        if [[ $mi_manual != true ]]; then
'''] + ["    " + row for row in lines[681:684]] + ["        fi\n"]
    lines[604:604] = ["    local mi_manual=false\n"]
    result = "".join(lines).encode("utf-8")
    if sha256(result).hexdigest() != RESULT:
        raise ValueError("Unexpected result")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    result = transform(args.source.read_bytes())
    with args.destination.open("xb") as out:
        out.write(result)
