###### -- build qfo submission tables from the DAG results --------------------

suppressMessages(library(SynExtend))
suppressMessages(library(igraph))

# usage:
# ...$ Rscript <this_script.R> <optional_arg1> <optional_arg2> <optional_arg3>
# 
# this script takes in 3 arguments by position:
# pos1: input table, as 5 column condensation of reciprocal best blast hits
# ... data manipulation is performed through col names, so those must match
# ... the expected names (enumerated below)
# ... cols == p1 (partner 1), p2 (partner 2), pid (percent id), evl (e-value), bts (bitscore)
# pos2: directory to deposit results
# pos3: verbosity

# other notes:
# exolabel is implemented in synextend so we assume it exists if synextend
# loaded correctly
# and we test for MCL presence at the beginning of the code body

###### -- helper function -----------------------------------------------------

# ingest a table with required columns:
# p1, p2
# optional columns
# pid, evl, bts

# return a pairs list from p1 and p2 that represents the communities returned
# by the specified community detection algorithm 

# both mcl and exolabel return the nodes by community, not the surviving
# and relevant edges, so we need to perform a little gymnastics to get the
# edge list to pass to QFO, this represents a choice; we can either infer
# that each cluster returned by either algorithm is a complete linkage cluster
# or we can subset the initial edge list to only edges where both nodes are
# assigned to the same label, the second choice is likely the more correct
# choice, but i think neither is *technically* the strict representation of the
# underlying algorithm choices...
# i.e. mcl can hypothetically cut edges interior to a community to a node that
# is retained in ultimately retained in that community through a particularly
# strong edge, in this hypothetical, edges that mcl has discarded are retained
# by our inference

# linkage types supported:
# complete, initial
# community detection algos supports:
# exolabel, mcl
# knobs to turn for exolabel:
# add_self_loops = c(FALSE, 0.2, 0.4)
# knobs to turn for mcl:
# i = 1.5, 2, 4
# 

ProduceQFOInputs <- function(input,
                             detect_method = c("exolabel",
                                               "mcl"),
                             inflation = 2,
                             self_loops = FALSE,
                             linkage = c("initial",
                                         "complete"),
                             return_initial_indices = FALSE,
                             verbose = FALSE) {
  
  ###### -- overhead ----------------------------------------------------------
  
  detect_method <- match.arg(arg = detect_method,
                             choices = c("exolabel",
                                         "mcl"))
  linkage <- match.arg(arg = linkage,
                       choices = c("initial",
                                   "complete"))
  if (inflation < 0 |
      inflation > 5) {
    stop("inflation parameter for mcl is bounded by 0 and 5 in this implementation")
  }
  if (!is.logical(self_loops)) {
    if (self_loops > 1 |
        self_loops < 0) {
      stop("when self loops is not a logical, it is bounded by 0 and 1 for this implementation")
    }
  }
  if (detect_method == "exolabel") {
    if (any(!(c("p1", "p2", "pid") %in% colnames(input)))) {
      stop("when testing exolabel, 'input' must contain the columns 'p1', 'p2', and 'pid'")
    }
    if (any(input[, "pid"] < 0) |
        any(input[, "pid"] > 1)) {
      stop("input column 'pid' values must be greater than 0 and less than or equal to 1")
    }
  }
  if (detect_method == "mcl") {
    if (!nzchar(Sys.which("mcl"))) {
      stop("mcl executable not detected")
    }
    if (any(!(c("p1", "p2", "evl") %in% colnames(input)))) {
      stop("when testing mcl, 'input' must contain the columns 'p1', 'p2', and 'evl'")
    }
    if (any(input[, "evl"] > 10) |
        any(input[, "evl"] < 0)) {
      stop("input column 'evl' values must be greater than 0 and less than or equal to 10")
    }
  }
  
  ###### -- helper functions --------------------------------------------------
  
  CaptureAllInitialPairs <- function(clusters,
                                     initial_pairs) {
    ######
    # Error Checking
    ######
    if (!is.list(clusters)) {
      stop("'clusters' must be a list of vertex vectors.")
    }
    if (!is.data.frame(initial_pairs) &&
        !is.matrix(initial_pairs)) {
      stop("'initial_pairs' must be a data.frame or matrix.")
    }
    if (ncol(initial_pairs) < 2L) {
      stop("'initial_pairs' must have at least two columns.")
    }
    
    # flatten clusters into one vertex -> cluster lookup
    cluster_sizes <- lengths(clusters)
    all_vertices <- as.character(unlist(x = clusters,
                                        use.names = FALSE))
    vertex_cluster <- rep(x = seq_along(clusters),
                          times = cluster_sizes)
    
    if (anyDuplicated(all_vertices) > 0L) {
      stop("a vertex appears in more than one cluster; clusters must be disjoint.")
    }
    
    # one hash lookup per edge endpoint, instead of one per edge per cluster
    c1 <- vertex_cluster[match(x = as.character(initial_pairs[, "p1", drop = TRUE]),
                               table = all_vertices)]
    c2 <- vertex_cluster[match(x = as.character(initial_pairs[, "p2", drop = TRUE]),
                               table = all_vertices)]
    
    # an edge belongs to a cluster only when both ends land in the same one
    check_this <- !is.na(c1) &
      !is.na(c2) &
      c1 == c2
    w <- which(check_this)
    
    # factor levels keep clusters with zero edges as integer(0) entries
    res <- split(x = w,
                 f = factor(x = c1[w],
                            levels = seq_along(clusters)))
    names(res) <- names(clusters)
    
    return(res)
  } # end function
  
  AllvsAll <- function(vec) {
    
    s1 <- length(vec)
    s2 <- length(vec) - 1
    s3 <- s1 * s2 / 2
    res <- vector(mode = "list",
                  length = s3)
    count <- 1
    for (d1 in seq(s2)) {
      for (d2 in (d1 + 1):s1) {
        res[[count]] <- c(vec[d1], vec[d2])
        count <- count + 1
      }
    }
    res <- as.data.frame(do.call(rbind,
                                 res))
  }
  
  ###### -- function body -----------------------------------------------------
  
  tmp01 <- tempfile(fileext = ".tsv")
  tmp02 <- tempfile(fileext = ".function.out")
  
  if (detect_method == "exolabel") {
    write.table(x = input[, c("p1", "p2", "pid")],
                sep = "\t",
                append = FALSE,
                quote = FALSE,
                row.names = FALSE,
                col.names = FALSE,
                file = tmp01)
    
    curr_res <- ExoLabel(edgelistfiles = tmp01,
                         outfile = tmp02,
                         add_self_loops = self_loops,
                         verbose = verbose)
    # import results
    curr_clusts <- read.table(tmp02)
    # convert to a list
    curr_clusts <- tapply(X = curr_clusts$V1,
                          INDEX = curr_clusts$V2,
                          c)
    # drop clusters of size 1
    curr_clusts <- curr_clusts[lengths(curr_clusts) > 1]
    
  } else if (detect_method == "mcl") {
    write.table(x = input[, c("p1", "p2", "evl")],
                sep = "\t",
                append = FALSE,
                quote = FALSE,
                row.names = FALSE,
                col.names = FALSE,
                file = tmp01)
    
    curr_res <- system(command = paste("mcl",
                                       tmp01,
                                       "--abc",
                                       "--abc-neg-log10",
                                       "-I",
                                       inflation,
                                       "-o",
                                       tmp02),
                       intern = TRUE,
                       ignore.stderr = if(verbose) {
                         FALSE
                       } else {
                         TRUE
                       })
    # import results
    curr_clusts <- readLines(tmp02)
    # convert to a list
    curr_clusts <- strsplit(curr_clusts,
                            split = "\t",
                            fixed = TRUE)
    # drop clusters of size 1
    curr_clusts <- curr_clusts[lengths(curr_clusts) > 1]
  }
  
  if (length(curr_clusts) == 0) {
    if (verbose) {
      warning("no communities larger than size 2 were observered")
    }
    return(input[, c("p1", "p2")])
  }
  
  if (linkage == "complete") {
    submit_format <- lapply(X = curr_clusts,
                            FUN = function(x) {
                              AllvsAll(x)
                            })
    submit_format <- do.call(rbind,
                             submit_format)
  } else if (linkage == "initial") {
    submit_format <- CaptureAllInitialPairs(clusters = curr_clusts,
                                            initial_pairs = input)
    if (return_initial_indices) {
      return(submit_format)
    }
    submit_format <- unlist(submit_format)
    submit_format <- input[sort(submit_format), c("p1", "p2")]
  }
  return(submit_format)
}

###### -- arg parsing ---------------------------------------------------------

default_arguments <- c("~/Data/qfo_placeholder/rbh_res.tsv.xz",
                       "results",
                       "TRUE")
user_arguments <- commandArgs(trailingOnly = TRUE)

working_arguments <- default_arguments
if (length(user_arguments) > 0) {
  working_arguments[seq_along(user_arguments)] <- user_arguments
}
working_verbose <- as.logical(working_arguments[3])

if (working_verbose) {
  cat("script is running with the arguments:\n\tinput table:",
      working_arguments[1],
      "\n\tresults directory:",
      working_arguments[2],
      "\n\tverbosity:",
      working_arguments[3],
      "\n",
      "\nThis script was written for QFO submissions specifically and may not be appropriate for other use cases.\n")
}

if (!dir.exists(working_arguments[2])) {
  dir.create(working_arguments[2])
  if (working_verbose) {
    cat(paste0("'",
               working_arguments[2],
               "'"),
        "directory created!\n")
  }
} else {
  if (working_verbose) {
    cat(paste0("'",
               working_arguments[2],
               "'"),
        "directory already exists.\n")
  }
}

# ingest the first argument
out_tbl <- read.table(file = working_arguments[1],
                      header = TRUE)

if (working_verbose) {
  cat("ingested table contains",
      nrow(out_tbl),
      "rows!",
      "\n")
}

if (ncol(out_tbl) != 5) {
  stop("input table requires 5 columns")
}
required_col_names <- c("p1", "p2", "pid", "evl", "bts")
if (!all(colnames(out_tbl) %in% required_col_names)) {
  stop("input table requires the columns: 'p1', 'p2', 'pid', 'evl', 'bts'")
}

###### -- code body -----------------------------------------------------------

# check for mcl before we do anything just because:
if (!nzchar(Sys.which("mcl"))) {
  stop("mcl executable not detected")
}

write.table(x = out_tbl[, c("p1", "p2")],
            file = paste0(working_arguments[2],
                          "/rbh_plain.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")

if (working_verbose) {
  t_start <- Sys.time()
}
res1 <- ProduceQFOInputs(input = out_tbl,
                         detect_method = "exolabel",
                         self_loops = FALSE,
                         linkage = "initial",
                         verbose = working_verbose)
write.table(x = res1,
            file = paste0(working_arguments[2],
                          "/rbh_exolabel_0.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")
if (working_verbose) {
  t_end <- Sys.time()
  t_elapsed <- difftime(time1 = t_end,
                        time2 = t_start,
                        units = "secs")
  res_rows <- nrow(res1)
  cat("exolabel results without self loops (the default) created in",
      t_elapsed,
      "seconds",
      "!\n",
      "total rows in this result:",
      res_rows,
      "!\n")
}

if (working_verbose) {
  t_start <- Sys.time()
}
res2 <- ProduceQFOInputs(input = out_tbl,
                         detect_method = "exolabel",
                         self_loops = 0.2,
                         linkage = "initial",
                         verbose = working_verbose)
write.table(x = res2,
            file = paste0(working_arguments[2],
                          "/rbh_exolabel_2.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")
if (working_verbose) {
  t_end <- Sys.time()
  t_elapsed <- difftime(time1 = t_end,
                        time2 = t_start,
                        units = "secs")
  res_rows <- nrow(res2)
  cat("exolabel results with self loops at 0.2 created in:",
      t_elapsed,
      "seconds",
      "!\n",
      "total rows in this result:",
      res_rows,
      "!\n")
}

if (working_verbose) {
  t_start <- Sys.time()
}
res3 <- ProduceQFOInputs(input = out_tbl,
                         detect_method = "exolabel",
                         self_loops = 0.4,
                         linkage = "initial",
                         verbose = working_verbose)
write.table(x = res3,
            file = paste0(working_arguments[2],
                          "/rbh_exolabel_4.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")
if (working_verbose) {
  t_end <- Sys.time()
  t_elapsed <- difftime(time1 = t_end,
                        time2 = t_start,
                        units = "secs")
  res_rows <- nrow(res3)
  cat("exolabel results with self loops at 0.4 created in:",
      t_elapsed,
      "seconds",
      "!\n",
      "total rows in this result:",
      res_rows,
      "!\n")
}

if (working_verbose) {
  t_start <- Sys.time()
}
res4 <- ProduceQFOInputs(input = out_tbl,
                         detect_method = "mcl",
                         inflation = 1.5,
                         linkage = "initial",
                         verbose = working_verbose)
write.table(x = res4,
            file = paste0(working_arguments[2],
                          "/rbh_mcl_1_5.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")
if (working_verbose) {
  t_end <- Sys.time()
  t_elapsed <- difftime(time1 = t_end,
                        time2 = t_start,
                        units = "secs")
  res_rows <- nrow(res4)
  cat("mcl results with an inflation parameter of 1.5 created in:",
      t_elapsed,
      "seconds",
      "!\n",
      "total rows in this result:",
      res_rows,
      "!\n")
}

if (working_verbose) {
  t_start <- Sys.time()
}
res5 <- ProduceQFOInputs(input = out_tbl,
                         detect_method = "mcl",
                         inflation = 2,
                         linkage = "initial",
                         verbose = working_verbose)
write.table(x = res5,
            file = paste0(working_arguments[2],
                          "/rbh_mcl_2_0.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")
if (working_verbose) {
  t_end <- Sys.time()
  t_elapsed <- difftime(time1 = t_end,
                        time2 = t_start,
                        units = "secs")
  res_rows <- nrow(res5)
  cat("mcl results with an inflation parameter of 2 (the default) created in:",
      t_elapsed,
      "seconds",
      "!\n",
      "total rows in this result:",
      res_rows,
      "!\n")
}

if (working_verbose) {
  t_start <- Sys.time()
}
res6 <- ProduceQFOInputs(input = out_tbl,
                         detect_method = "mcl",
                         inflation = 4,
                         linkage = "initial",
                         verbose = working_verbose)
write.table(x = res6,
            file = paste0(working_arguments[2],
                          "/rbh_mcl_4_0.tsv"),
            append = FALSE,
            quote = FALSE,
            col.names = FALSE,
            row.names = FALSE,
            sep = "\t")
if (working_verbose) {
  t_end <- Sys.time()
  t_elapsed <- difftime(time1 = t_end,
                        time2 = t_start,
                        units = "secs")
  res_rows <- nrow(res6)
  cat("mcl results with an inflation parameter of 4 created in:",
      t_elapsed,
      "seconds",
      "!\n",
      "total rows in this result:",
      res_rows,
      "!\n")
}

