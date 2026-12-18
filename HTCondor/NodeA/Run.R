###### -- run a single comparison in the all-vs-all upper triangle ------------

###### -- NOTES ---------------------------------------------------------------
# Run.R ingests three positional arguments as data inputs
# this is run on the OSG where we have granular control over our
# resources, this script and the entire first node of the DAG are set up for
# worker nodes with 4 cores

###### -- CODE BODY -----------------------------------------------------------

# this is not necessarily *really* important, but it pulls in all the
# tools I'm familiar with
suppressMessages(library(SynExtend))

list.files()

arguments <- commandArgs(trailingOnly = TRUE)
persistentid <- arguments[1]
search_space <- arguments[2:3]
search_space <- basename(search_space)

tmp_dir01 <- tempfile()
dir.create(tmp_dir01)
seq_faas <- seq_ids <- vector(mode = "character",
                              length = 2)

for (d1 in seq_along(search_space)) {
  placeholder_01 <- readAAStringSet(search_space[d1])
  seq_ids[d1] <- paste0(tmp_dir01,
                        "/seqs",
                        formatC(x = d1,
                                width = 2,
                                format = "d",
                                flag = 0))
  seq_faas[d1] <- paste0(seq_ids[d1],
                         ".faa")
  writeXStringSet(x = placeholder_01,
                  filepath = seq_faas[d1])
  placeholder_02 <- system(command = paste("makeblastdb",
                                           "-in",
                                           seq_faas[d1],
                                           "-dbtype prot",
                                           "-out",
                                           seq_ids[d1]),
                           intern = TRUE)
}

val1 <- system(command = paste("blastp",
                               "-query",
                               seq_faas[1],
                               "-db",
                               seq_ids[2],
                               "-outfmt 6",
                               "-num_threads 4",
                               "-evalue 1e-3"),
               intern = TRUE,
               ignore.stderr = TRUE)

val2 <- system(command = paste("blastp",
                               "-query",
                               seq_faas[2],
                               "-db",
                               seq_ids[1],
                               "-outfmt 6",
                               "-num_threads 4",
                               "-evalue 1e-3"),
               intern = TRUE,
               ignore.stderr = TRUE)

# parse fmt 6
# qseqid sseqid pident length mismatch gapopen qstart qend sstart send evalue bitscore
val1 <- do.call(rbind,
                strsplit(x = val1,
                         split = "\t",
                         fixed = TRUE))
val1 <- data.frame("id1" = val1[, 1],
                   "id2" = val1[, 2],
                   "pident" = as.numeric(val1[, 3]),
                   "length" = as.integer(val1[, 4]),
                   "mismatch" = as.integer(val1[, 5]),
                   "gapopen" = as.integer(val1[, 6]),
                   "qstart" = as.integer(val1[, 7]),
                   "qend" = as.integer(val1[, 8]),
                   "sstart" = as.integer(val1[, 9]),
                   "send" = as.integer(val1[, 10]),
                   "evalue" = as.numeric(val1[, 11]),
                   "bitscore" = as.numeric(val1[, 12]))
val2 <- do.call(rbind,
                strsplit(x = val2,
                         split = "\t",
                         fixed = TRUE))
val2 <- data.frame("id1" = val2[, 1],
                   "id2" = val2[, 2],
                   "pident" = as.numeric(val2[, 3]),
                   "length" = as.integer(val2[, 4]),
                   "mismatch" = as.integer(val2[, 5]),
                   "gapopen" = as.integer(val2[, 6]),
                   "qstart" = as.integer(val2[, 7]),
                   "qend" = as.integer(val2[, 8]),
                   "sstart" = as.integer(val2[, 9]),
                   "send" = as.integer(val2[, 10]),
                   "evalue" = as.numeric(val2[, 11]),
                   "bitscore" = as.numeric(val2[, 12]))

# condense to the best matches
# forward
u1 <- val1[order(val1[, "evalue"],
                 val1[, "bitscore"],
                 decreasing = c(FALSE,
                                TRUE)), ]
u1 <- u1[!duplicated(u1[, "id1"]), ]

# reverse
u2 <- val2[order(val2[, "evalue"],
                 val2[, "bitscore"],
                 decreasing = c(FALSE,
                                TRUE)), ]
u2 <- u2[!duplicated(u2[, "id1"]), ]

f_ids <- paste(u1[, "id1"],
               u1[, "id2"],
               sep = "_")
r_ids <- paste(u2[, "id2"],
               u2[, "id1"],
               sep = "_")

# get the matches
if (length(f_ids) >= length(r_ids)) {
  index01 <- match(x = r_ids,
                   table = f_ids)
  p1 <- u1[index01[!is.na(index01)], ]
  p2 <- u2[!is.na(index01), ]
} else {
  index01 <- match(x = f_ids,
                   table = r_ids)
  p1 <- u1[!is.na(index01), ]
  p2 <- u2[index01[!is.na(index01)], ]
}

if (nrow(p1) > 0) {
  result <- data.frame("p1" = p1[, 1L],
                       "p2" = p1[, 2L],
                       "fpid" = p1[, 3L],
                       "feval" = p1[, 11L],
                       "fbit" = p1[, 12L],
                       "rpid" = p2[, 3L],
                       "reval" = p2[, 11L],
                       "rbit" = p2[, 12L],
                       stringsAsFactors = FALSE)
} else {
  result <- data.frame("p1" = character(),
                       "p2" = character(),
                       "fpid" = numeric(),
                       "feval" = numeric(),
                       "fbit" = numeric(),
                       "rpid" = numeric(),
                       "reval" = numeric(),
                       "rbit" = numeric(),
                       stringsAsFactors = FALSE)
}

write.table(x = result,
            sep = "\t",
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            file = paste0("rbh_res",
                          formatC(x = as.integer(persistentid),
                                  width = 5,
                                  flag = 0,
                                  format = "d"),
                          ".tsv"))

