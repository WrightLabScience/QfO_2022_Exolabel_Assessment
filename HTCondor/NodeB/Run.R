###### -- build out mcl and exolabel input files ------------------------------

library(SynExtend)

# this is a pretty deadhead job,
# we're just going to build a single flat table and send it home for the DAG
# to perform other tasks with (or just to use off line)

tmp_dir <- tempfile()
dir.create(tmp_dir)
untar(tarfile = "all_tables.tar.gz",
      exdir = tmp_dir)
files01 <- list.files(path = tmp_dir,
                      full.names = TRUE)

pBar <- txtProgressBar(style = 1)
PBAR <- length(files01)
res <- vector(mode = "list",
              length = PBAR)

for (d1 in seq_along(res)) {
  res[[d1]] <- read.table(file = files01[[d1]],
                          header = FALSE)
  
  setTxtProgressBar(pb = pBar,
                    value = d1 / PBAR)
}

res <- do.call(rbind,
               res)

# one of our big changes is shifting pid down into 0-1 from 0-100
# we also need to trim the extra parts of the sequence identifiers to
# match QfO's submission format
out_tbl <- data.frame("p1" = sub(pattern = "\\|.*$",
                                 x = sub(pattern = "^[^|]*\\|",
                                         x = res[, 1],
                                         replacement = ""),
                                 replacement = ""),
                      "p2" = sub(pattern = "\\|.*$",
                                 x = sub(pattern = "^[^|]*\\|",
                                         x = res[, 2],
                                         replacement = ""),
                                 replacement = ""),
                      "pid" = pmax(res[, 3],
                                   res[, 6]) * 0.01,
                      "evl" = pmin(res[, 4],
                                   res[, 7]),
                      "bts" = pmax(res[, 5],
                                   res[, 8]))

# file() should be able to automatically detect xz, so read.table() should
# import this without complaint
# default compression level is 6 for gz and xz
out_con <- xzfile(description = "rbh_res.tsv.xz",
                  open = "wt")

write.table(x = out_tbl,
            sep = "\t",
            row.names = FALSE,
            col.names = TRUE,
            append = FALSE,
            quote = FALSE,
            file = out_con)

close(out_con)


