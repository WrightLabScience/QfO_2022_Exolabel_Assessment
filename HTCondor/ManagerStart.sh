#! /bin/bash

# check capabilities and prerequisites before anything else

# our target json file
config_file="config.json"

if [[ ! -f ${config_file} ]]; then
  printf "  Config file not found!\n" >> SummaryFiles/log.txt
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  printf "  'jq' is required for this script\n" >> SummaryFiles/log.txt
  exit 1
fi


target_tarball=$(jq -r '.target_tarball // empty' "$config_file")
working_data_dir=$(jq -r '.working_data_dir // empty' "$config_file")
detect_pattern=$(jq -r '.detect_pattern // empty' "$config_file")
watcher_limit=$(jq -r '.watcher_limit // empty' $config_file)
container_image=$(jq -r '.resources.container.synextend // empty' "$config_file")
request_cpus=$(jq -r '.resources.request_cpus // empty' "$config_file")
request_memory=$(jq -r '.resources.request_memory // empty' "$config_file")
request_disk=$(jq -r '.resources.request_disk // empty' "$config_file")

if [[ -z "$target_tarball" ]]; then
  printf "  'target_tarball' is missing or empty in %s\n" ${config_file} >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${working_data_dir}" ]]; then
  printf "  'working_data_dir' is missing or empty in %s\n" ${config_file} >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${detect_pattern}" ]]; then
  printf "  'detect_pattern' is missing or empty in %s\n" ${config_file} >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${watcher_limit}" ]]; then
  printf "  'watcher_limit' is missing or empty in %s\n" ${config_file} >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${container_image}" ]]; then
  printf "  'resources.container.synextend' is missing or empty in %s\n" "${config_file}" >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${request_cpus}" ]]; then
  printf "  'resources.request_cpus' is missing or empty in %s\n" "${config_file}" >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${request_memory}" ]]; then
  printf "  'resources.request_memory' is missing or empty in %s\n" "${config_file}" >> SummaryFiles/log.txt
  exit 1
fi
if [[ -z "${request_disk}" ]]; then
  printf "  'resources.request_disk' is missing or empty in %s\n" "${config_file}" >> SummaryFiles/log.txt
  exit 1
fi

if [ -e "SummaryFiles/tracker.txt" ]; then
  lineval=$(tail -n 1 "SummaryFiles/tracker.txt")
  iteration=$(echo $lineval | cut -d " " -f1)
  # totalcount=$(echo $lineval | cut -d ':' -f5)
  ((iteration++))
  printf "%d\n" ${iteration} >> SummaryFiles/tracker.txt
else
  iteration=1
  printf "%d\n" ${iteration} > SummaryFiles/tracker.txt
fi

val01=$(date '+%Y-%m-%d %H:%M:%S %Z')
printf "[[${val01}]]: Manager.dag starting iteration %d\n" ${iteration} >> SummaryFiles/log.txt

# our DAG that we write out to:
DAG="Run.dag"
# 3600 seconds in an hour: 7200 == 2hr, 14400 == 4hr, etc
WatcherCount="${watcher_limit}"

# check for -and delete if present- the existence of 
# log and rescue files from a previous iteration
for file in NodeA/${DAG}*; do
  if [ -f $file ]; then
    rm $file
  fi
done

# this instantiates the DAG with the watcher at it's head as a SERVICE
sed -e "s/PLACEHOLDER/${WatcherCount}/g" Watcher/Chronos.txt > ${DAG}

# temp dir for convenience
tmp01=$(mktemp -d)
trap 'rm -rf "${tmp01}"' EXIT

cat > "${tmp01}/identify_remaining.awk" << 'capture_this'
# awk script: build remaining comparisons txt file
# from completed txt file and expected txt file
# both inputs are single column txt files
# we use awk here instead of grep because it's slightly more robust
# invocation:
# awk -f thisfile <completed.txt> <expected.txt>

FILENAME == ARGV[1] {
  # the ... = 1 part is arbitrary, we're sending this to an associated array
  completed[$0] = 1
  next
}

FILENAME == ARGV[2] {
  if (!($0 in completed)) {
    print
  }
}
capture_this

# in awk $0 references the entire line, in cases where each line is a single
# entry, $1 is roughly equivalent to $0
cat > "${tmp01}/build_dag.awk" << 'capture_this'
# awk script, given a list of remaining results, build the DAG body
# this is pretty use case specific because I'm building named arguments
# that are being passed to the submit file, but the form here is
# roughly generalizable

# invocation:
# awk -f thisfile <remaining.txt> <planning.txt>

FILENAME == ARGV[1] {
  remaining[$0] = 1
  next
}

FILENAME == ARGV[2] {
  resultfile = sprintf("rbh_res%05d.tsv", $1)
  if (resultfile in remaining) {
    print "JOB " $1 " NodeA/Run.sub"
    print "VARS " $1 \
      " PersistentID=\""$1"\"" \
      " InputA=\""$2"\"" \
      " InputB=\""$3"\""
  }
}
capture_this

# files01="identified_files.txt"
# files02="expected_results.txt"
# files03="completed_results.txt"
# files04="plan_comparisons.txt"
# files05="remaining.txt"

ingestfiles="identified_files.txt"
expected="results_expected.txt"
completed="results_completed.txt"
remaining="results_remaining.txt"
planning="comparisons_planned.txt"

if [[ ! -d "${working_data_dir}" ]]; then
  # eval on config inputs is ... risky, but for now we wing it ...
  # target_tarball=$(eval echo "$target_tarball")
  mkdir -p "${working_data_dir}"
  if ! tar -xzf "${target_tarball}" -C "${working_data_dir}"; then
    printf "failed to extract %s into %s\n" "${target_tarball}" "${working_data_dir}" >> SummaryFiles/log.txt
    exit 1
  fi
  # tar -xzf "${target_tarball}" -C "${working_data_dir}"
  
  # populate ingestfiles here once
  match_count=0
  while IFS= read -r -d '' filepath; do
    filename=$(basename -- "$filepath")
    if [[ "$filename" =~ $detect_pattern ]]; then
        printf '%s\n' "$filepath" >> "${ingestfiles}"
        match_count=$((match_count + 1))
    fi
  done < <(find "${working_data_dir}" -type f -print0)
  
  time_stamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
  if [ ${match_count} -le 1 ]; then
    printf "[[%s]]: at least two files must be identified, %d\n" "${time_stamp}" ${match_count} >> SummaryFiles/log.txt
    exit 1
  else
    printf "[[%s]]: %d files detected, building Run.dag\n" "${time_stamp}" ${match_count} >> SummaryFiles/log.txt
  fi
  
  # if the planning file doesn't exist, we need to create both the planning file
  # and the expected results file
  if [ ! -f ${planning} ]; then
    # build the expected results file
    # and the comparison map
    compare_these=()
    while IFS= read -r line || [[ -n "$line" ]]; do
      if [[ -n "$line" ]]; then
        compare_these+=("$line")
      fi
    done < "${ingestfiles}"

    item_count=${#compare_these[@]}
    pair_index=0
    # zero out our files...
    printf '' > "${expected}"
    printf '' > "${completed}"
    printf '' > "${planning}"

    # Generate all unique unordered pairs (i < j), i.e. combinations, not
    # permutations: cat/dog is generated, dog/cat is not; no item is paired
    # with itself.
    for (( i = 0; i < item_count - 1; i++ )); do
      for (( j = i + 1; j < item_count; j++ )); do
        pair_index=$((pair_index + 1))
        
        # build the planning file
        printf '%d %s %s\n' "$pair_index" "${compare_these[$i]}" "${compare_these[$j]}" >> "${planning}"
        # build the expected results file
        printf 'rbh_res%05d.tsv\n' "$pair_index" >> "${expected}"
      done
    done
    time_stamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
    res_count=$(wc -l < "${expected}")
    printf "[[%s]]: expected results list and planning files generated for %d total comparisons\n" "${time_stamp}" ${res_count} >> SummaryFiles/log.txt
  fi
else
  # working data directory exists here
  # check for files that matter
  if [ ! -f "${ingestfiles}" ]; then
    printf "  working directory exists, but detected files list is absent \n" >> SummaryFiles/log.txt
    exit 1
  fi
  if [ ! -f "${expected}" ]; then
    printf "  working directory exists, but expected results list is absent \n" >> SummaryFiles/log.txt
    exit 1
  fi
  # we can skip completed -- completed results, because the DAG may have triggered and struggled for
  # a normal or expected reason
  if [ ! -f "${planning}" ]; then
    printf "  working directory exists, but comparison map file is absent \n" >> SummaryFiles/log.txt
    exit 1
  fi
fi

# rewrite the result file names that haven't been accounted for yet
# the post script should identify the completed files! we created an empty
# 'completed' file at the beginning, but we don't populate it till the post script
awk -f "${tmp01}/identify_remaining.awk" ${completed} ${expected} > ${remaining}

submitted_lines=$(wc -l < ${remaining})
time_stamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
printf "[[%s]]: NodeA SUBDAG written for %d remaining files\n" "${time_stamp}" ${submitted_lines} >> SummaryFiles/log.txt

# write the heart of the dag
printf "\n" >> "${DAG}"
awk -f "${tmp01}/build_dag.awk" ${remaining} ${planning} >> "${DAG}"

# resource/container values shared by every node this iteration
printf '\nVARS ALL_NODES SingularityImage="%s" RequestCpus="%s" RequestMemory="%s" RequestDisk="%s"' \
  "${container_image}" \
  "${request_cpus}" \
  "${request_memory}" \
  "${request_disk}" >> "${DAG}"

# append the service's other line
printf "\nABORT-DAG-ON WATCHER 2 RETURN 1\n" >> "${DAG}"
mv "${DAG}" NodeA/"${DAG}"

