#! /bin/bash

# if we have all the expected results, end gracefully,
# if not, nuke the subdag files and re-trigger the start script

ingestfiles="identified_files.txt"
expected="results_expected.txt"
completed="results_completed.txt"
remaining="results_remaining.txt"
planning="comparisons_planned.txt"
tbl_tarball="all_tables.tar.gz"
curr_data_dir="DataNodeA"

time_stamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
if [ -e "SummaryFiles/tracker.txt" ]; then
  lineval=$(tail -n 1 "SummaryFiles/tracker.txt")
  iteration=$(echo $lineval | cut -d " " -f1)
else
  printf "[[%s]]'SummaryFiles/tracker.txt' appears absent\n" ${time_stamp} > SummaryFiles/tracker.txt
  exit 1
fi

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

tmp_completed="${tmp01}/completed.txt"
tmp_remaining="${tmp01}/remaining.txt"

# move the current completed jobs to a data folder and then collect all
# currently completed jobs
shopt -s nullglob

for file in rbh_res*.tsv; do
  if [[ -f ${file} ]]; then
    # hypothetically if i need to be defensive with file names i don't control
    # i should use mv -- "${source}" "${dest}"
    # where '--' is POSIX standard for marking the end of function options in
    # a function invocation
    mv "${file}" "${curr_data_dir}/"
  fi
done

for file in "${curr_data_dir}"/rbh_res*.tsv; do
  # no -s ${file} because we can return empty tables from the node legitimately
  if [[ -f $file ]]; then
    printf '%s\n' "${file##*/}"
  fi
done > "${tmp_completed}"

# 'completed' file at the beginning, but we don't populate it till the post script
awk -f "${tmp01}/identify_remaining.awk" ${tmp_completed} ${expected} > ${tmp_remaining}

completed_count=$(wc -l < "${tmp_completed}")
expected_count=$(wc -l < "${expected}")

time_stamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
if [ ${expected_count} -gt ${completed_count} ] && [ ${iteration} -lt 5 ]; then
  # DAG is incomplete, write some intelligent messages and exit 1
  cp "${tmp_completed}" "${completed}"
  cp "${tmp_remaining}" "${remaining}"
  printf "[[%s]] Node A SUBDAG completed %d of %d jobs on iteration %d\n" "${time_stamp}" "${completed_count}" "${expected_count}" "${iteration}" >> SummaryFiles/log.txt
  exit 1
else
  # DAG is complete, write some intelligent messages and exit 0
  cp "${tmp_completed}" "${completed}"
  cp "${tmp_remaining}" "${remaining}"
  printf "[[%s]] Node A SUBDAG has ended with %d of %d jobs complete on iteration %d\n" "${time_stamp}" "${completed_count}" "${expected_count}" "${iteration}" >> SummaryFiles/log.txt
  tar -czvf ${tbl_tarball} -C "${curr_data_dir}" -T "${completed}"
  exit 0
fi

