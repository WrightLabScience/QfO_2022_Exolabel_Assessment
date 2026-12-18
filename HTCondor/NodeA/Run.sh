#! /bin/sh

Rscript Run.R ${1} ${2} ${3}

# we enforce node success here and let the DAG sort it out by checking for
# the generated outputs
exit 0
