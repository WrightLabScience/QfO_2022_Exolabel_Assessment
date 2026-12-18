#! /bin/bash

# if we got to node b, the log should already contain counts and things, we just
# want to report something intelligent about the number of pairs we've identified
# at this point

expected_file="rbh_res.tsv.xz"
log_file="SummaryFiles/log.txt"

time_stamp=$(date '+%Y-%m-%d %H:%M:%S %Z')

if [[ ! -f ${expected_file} ]]; then
  printf "[[%s]] Manager.dag did not produce the expected %s result file. Please check Node B's error and out files!\n" "${time_stamp}" "${expected_file}" >> "${log_file}"
  exit 1
fi

xz_msg=$(xz -t -- "${expected_file}" 2>&1)
xz_status=$?
if [[ ${xz_status} -ne 0 ]]; then
  printf '[[%s]] Manager.dag produced the expected %s file, but it failed an xz integrity check (status %d): %s\n' "${time_stamp}" "${expected_file}" "${xz_status}" "${xz_msg}" >> "${log_file}"
  exit 1
fi

# get the line count
line_count=$(xz -dc -- "${expected_file}" | wc -l)
# strip any padding from wc and confirm we got a number
line_count=$(( line_count + 0 ))
# strip the header line
pair_count=$(( line_count - 1 ))

printf '[[%s]] Manager.dag appears complete! %d pairs identified in %s\n' "${time_stamp}" "${pair_count}" "${expected_file}" >> "${log_file}"
exit 0

