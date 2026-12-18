###### -- build a config file -------------------------------------------------

library(jsonlite)

# ManagerStart.sh ingests this json file and:
# unpacks data if it hasn't been unpacked already
# builds a list of expected results -- if one doesn't already exist
# checks for existing result files
# builds a DAG to generate result files that do not yet exist
# jq does its own escape sequence parsing, so regular expressions supplied
# to 'detect_pattern' should look R-ish, even though they'll be passed
# to shell tools
# the 2026 release has gz compressed fasta files, the 2022 release does not

x <- list("target_tarball" = "/ospool/ap41/data/npcooley/databases/QfO_release_2022_02_with_updated_UP000000437.tar.gz",
          "working_data_dir" = "ref_data",
          "detect_pattern" = "UP[0-9]+_[0-9]+\\.fasta$",
          "watcher_limit" = 57600,
          "resources" = list("container" = list("synextend" = "/cvmfs/singularity.opensciencegrid.org/npcooley/synextend:slim.1.23.2"),
                             "request_cpus" = 4,
                             "request_memory" = "16GB",
                             "request_disk" = "12GB"))

writeLines(text = toJSON(x,
                         auto_unbox = TRUE,
                         pretty = TRUE),
           con = "config.json")

# simplifyVector = TRUE is important for loading into R ...
# read_json("config.json", simplifyVector = TRUE)


