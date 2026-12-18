###### -- ingest some qfo benchmarking assessments and make some plots --------

# produce two plots: 'initial_plots_b.pdf' and 'initial_plots_b.png'

# specifically for:
# GO
# EC
# TreeFam-A
# SwissTrees


# usage:
# Rscript <this_script.R> <directory1> <directory2>
# directory1 should contain a subdirectory for every data set submitted for
# assessment
# directory2 is where the plot from this script should be deposited
# 

library(jsonlite)
library(magick)

###### -- helper functions ----------------------------------------------------

AddArrow <- function(x,
                     y,
                     label = "better",
                     label_pos = 1L) {
  if (!is.numeric(x) ||
      length(x) != 2L ||
      anyNA(x)) {
    stop("'x' must be two numbers, the start and end of the arrow.")
  }
  if (!is.numeric(y) ||
      length(y) != 2L ||
      anyNA(y)) {
    stop("'y' must be two numbers, the start and end of the arrow.")
  }
  
  x_user <- grconvertX(x = x,
                       from = "npc",
                       to = "user")
  y_user <- grconvertY(y = y,
                       from = "npc",
                       to = "user")
  
  arrows(x0 = x_user[1L],
         y0 = y_user[1L],
         x1 = x_user[2L],
         y1 = y_user[2L],
         length = 0.1,
         lwd = 2)
  # label sits at the tail of the arrow
  text(x = x_user[1L],
       y = y_user[1L],
       labels = label,
       pos = label_pos)
  
  return(invisible(NULL))
} # end function

user_arguments <- commandArgs(trailingOnly = TRUE)

if (length(user_arguments) != 2L) {
  stop("this script is intended to ingest qfo assessment files and send plots to a single directory")
}

files01 <- list.files(path = user_arguments[1L],
                      recursive = TRUE,
                      full.names = TRUE,
                      pattern = "assessment")

challenge_set <- c("GO",
                   "EC",
                   "SwissTrees",
                   "TreeFam-A",
                   "VGNC")
# metric_set <- c("TPR",
#                 "PPV")

val_source <- vapply(X = strsplit(x = files01,
                                  split = "/",
                                  fixed = TRUE),
                     FUN = function(x) {
                       # we assume the folder name is the second to last position
                       x[length(x) - 1L]
                     },
                     FUN.VALUE = vector(mode = "character",
                                        length = 1))


y <- lapply(X = files01,
            FUN = function(x) {
              z <- fromJSON(x)
              y <- lapply(X = challenge_set,
                          FUN = function(y) {
                            z[z$challenge_id == y, "metrics"]
                          })
              names(y) <- challenge_set
              return(y)
            })

z <- matrix(data = unlist(y,
                          recursive = FALSE),
            nrow = length(val_source),
            ncol = length(challenge_set),
            byrow = TRUE)

dimnames(z) <- list(val_source,
                    challenge_set)

challenge_go <- as.data.frame(do.call(rbind,
                                      lapply(X = z[, 1],
                                             FUN = function(x) {
                                               c(x$value[x$metric_id == "NR_ORTHOLOGS"],
                                                 x$value[x$metric_id == "avg Schlicker"])
                                             })))
colnames(challenge_go) <- c("NR_ORTHOLOGS",
                            "avg Schlicker")

challenge_ec <- as.data.frame(do.call(rbind,
                                      lapply(X = z[, 2],
                                             FUN = function(x) {
                                               c(x$value[x$metric_id == "NR_ORTHOLOGS"],
                                                 x$value[x$metric_id == "avg Schlicker"])
                                             })))
colnames(challenge_ec) <- c("NR_ORTHOLOGS",
                            "avg Schlicker")

challenge_swisstrees <- as.data.frame(do.call(rbind,
                                              lapply(X = z[, 3],
                                                     FUN = function(x) {
                                                       c(x$value[x$metric_id == "TPR"],
                                                         x$value[x$metric_id == "PPV"])
                                                     })))
colnames(challenge_swisstrees) <- c("TPR",
                                    "PPV")

challenge_treefam_a <- as.data.frame(do.call(rbind,
                                             lapply(X = z[, 4],
                                                    FUN = function(x) {
                                                      c(x$value[x$metric_id == "TPR"],
                                                        x$value[x$metric_id == "PPV"])
                                                    })))
colnames(challenge_treefam_a) <- c("TPR",
                                   "PPV")

challenge_vgnc <- as.data.frame(do.call(rbind,
                                        lapply(X = z[, 5],
                                               FUN = function(x) {
                                                 c(x$value[x$metric_id == "TPR"],
                                                   x$value[x$metric_id == "PPV"])
                                               })))
colnames(challenge_vgnc) <- c("TPR",
                              "PPV")

colvec01 <- c('#e6194B', '#3cb44b', '#ffe119', '#4363d8', '#f58231', '#42d4f4', '#f032e6', '#fabed4', '#469990', '#dcbeff', '#9A6324', '#fffac8', '#800000', '#aaffc3', '#000075', '#a9a9a9', '#ffffff', '#000000')

colvec02 <- colvec01[c(1,2,4,5,6,7,10)]
pchvec01 <- c(rep(16, 3),
              rep(15, 3),
              17)

# 8 2.5x2.5 square plots organized into 4 rows of paired plots by 'challenge_id'
pdf(file = paste0(user_arguments[2],
                  "/",
                  "initial_plots_b.pdf"),
    height = 7.5,
    width = 5)

layout(mat = matrix(data = 1:6,
                    nrow = 3,
                    ncol = 2,
                    byrow = TRUE))

par(mar = c(4,3,3,1),
    mgp = c(1.75,0.65,0))

# similarity of GO term annotations between orthologs for a subset of 
# orthologous pairs that has experimental evidence behind their GO terms
plot(x = challenge_go$NR_ORTHOLOGS,
     y = challenge_go$`avg Schlicker`,
     pch = pchvec01,
     col = colvec02,
     xlab = "Number of Orthologous Pairs",
     ylab = "Schlicker Score",
     main = "GO subset")
AddArrow(x = c(0.85, 0.95),
         y = c(0.85, 0.95))

# similarity of EC terms between orthologs for a subset that has
# predicted EC terms
plot(x = challenge_ec$NR_ORTHOLOGS,
     y = challenge_ec$`avg Schlicker`,
     pch = pchvec01,
     col = colvec02,
     xlab = "Number of Orthologous Pairs",
     ylab = "Schlicker Score",
     main = "EC subset")
AddArrow(x = c(0.85, 0.95),
         y = c(0.85, 0.95))

# agreement of predicted orthologs with high confidence reference gene trees
plot(x = challenge_swisstrees$TPR,
     y = challenge_swisstrees$PPV,
     pch = pchvec01,
     col = colvec02,
     xlab = "TPR",
     ylab = "PPV",
     main = "Swisstree test")
AddArrow(x = c(0.85, 0.95),
         y = c(0.85, 0.95))

# agreement of predicted orthologs with metazoan reference gene trees (larger than swiss tree)
plot(x = challenge_treefam_a$TPR,
     y = challenge_treefam_a$PPV,
     pch = pchvec01,
     col = colvec02,
     xlab = "TPR",
     ylab = "PPV",
     main = "Treefam-A test")
AddArrow(x = c(0.85, 0.95),
         y = c(0.85, 0.95))

# agreement with hand curated ortholog sets from the Vertebrate Gene Nomenclature Committee
plot(x = challenge_vgnc$TPR,
     y = challenge_vgnc$PPV,
     pch = pchvec01,
     col = colvec02,
     xlab = "TPR",
     ylab = "PPV",
     main = "VGNC test")
AddArrow(x = c(0.85, 0.95),
         y = c(0.85, 0.95))

plot(0,
     type = "n",
     frame.plot = FALSE,
     xaxt = "n",
     yaxt = "n",
     xlab = "",
     ylab = "")
legend("topleft",
       legend = c("el 0",
                  "el 0.2",
                  "el 0.4",
                  "mcl 1.5",
                  "mcl 2.0",
                  "mcl 4.0",
                  "rbh"),
       col = colvec02,
       pch = pchvec01)

dev.off()

fig <- image_read_pdf(path = paste0(user_arguments[2],
                                    "/",
                                    "initial_plots_b.pdf"),
                      pages = 1L,
                      density = 300L)
image_write(image = fig,
            path = paste0(user_arguments[2],
                          "/",
                          "initial_plots_b.png"),
            format = "png")

