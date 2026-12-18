###### -- ingest some qfo benchmarking assessments and make some plots --------

# specifically, plot out the results for four tree of life measures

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

challenge_set <- c("G_STD2_Luca",
                   "STD_Bacteria",
                   "G_STD2_Eukaryota",
                   "G_STD2_Fungi")
metric_set <- c("NR_ORTHOLOGS",
                "NR_COMPLETED_TREE_SAMPLINGS",
                "RF_DISTANCE",
                "FRAC_INCORRECT_TREES")

val_source <- vapply(X = strsplit(x = files01,
                                  split = "/",
                                  fixed = TRUE),
                     FUN = function(x) {
                       # we assume the folder name is the second to last position
                       x[length(x) - 1]
                     },
                     FUN.VALUE = vector(mode = "character",
                                        length = 1))

# extract our relevant data
challenge_luca <- challenge_eukaryota <- challenge_fungi <- challenge_bacteria <- vector(mode = "list",
                                                                                         length = length(files01))

for (d1 in seq_along(val_source)) {
  x <- fromJSON(files01[d1])
  challenge_luca[[d1]] <- x[x$challenge_id == "G_STD2_Luca", "metrics"]
  challenge_bacteria[[d1]] <- x[x$challenge_id == "STD_Bacteria", "metrics"]
  challenge_eukaryota[[d1]] <- x[x$challenge_id == "G_STD2_Eukaryota", "metrics"]
  challenge_fungi[[d1]] <- x[x$challenge_id == "G_STD2_Fungi", "metrics"]
}

names(challenge_luca) <- val_source

# sort everything into some tables
# we're relying on no missing values here, i.e. every challenge and submission contains the same metric set
luca_vals <- luca_stderr <- bacteria_vals <- bacteria_stderr <- eukaryota_vals <- eukaryota_stderr <- fungi_vals <- fungi_stderr <- vector(mode = "list",
                                                                                                                                           length = length(val_source))

for (d1 in seq_along(val_source)) {
  m <- match(x = challenge_luca[[d1]]$metric_id,
             table = metric_set)
  luca_vals[[d1]] <- challenge_luca[[d1]]$value[m]
  luca_stderr[[d1]] <- challenge_luca[[d1]]$stderr[m]
  bacteria_vals[[d1]] <- challenge_bacteria[[d1]]$value[m]
  bacteria_stderr[[d1]] <- challenge_bacteria[[d1]]$stderr[m]
  eukaryota_vals[[d1]] <- challenge_eukaryota[[d1]]$value[m]
  eukaryota_stderr[[d1]] <- challenge_eukaryota[[d1]]$stderr[m]
  fungi_vals[[d1]] <- challenge_fungi[[d1]]$value[m]
  fungi_stderr[[d1]] <- challenge_fungi[[d1]]$stderr[m]
}

names(luca_vals) <- names(luca_stderr) <- names(bacteria_vals) <- names(bacteria_stderr) <- names(eukaryota_vals) <- names(eukaryota_stderr) <- names(fungi_vals) <- names(fungi_stderr) <- val_source

luca_vals <- as.data.frame(luca_vals)
luca_stderr <- as.data.frame(luca_stderr)

bacteria_vals <- as.data.frame(bacteria_vals)
bacteria_stderr <- as.data.frame(bacteria_stderr)

eukaryota_vals <- as.data.frame(eukaryota_vals)
eukaryota_stderr <- as.data.frame(eukaryota_stderr)

fungi_vals <- as.data.frame(fungi_vals)
fungi_stderr <- as.data.frame(fungi_stderr)

rownames(luca_vals) <- rownames(luca_stderr) <- rownames(bacteria_vals) <- rownames(bacteria_stderr) <- rownames(eukaryota_vals) <- rownames(eukaryota_stderr) <- rownames(fungi_vals) <- rownames(fungi_stderr) <- metric_set

colvec01 <- c('#e6194B', '#3cb44b', '#ffe119', '#4363d8', '#f58231', '#42d4f4', '#f032e6', '#fabed4', '#469990', '#dcbeff', '#9A6324', '#fffac8', '#800000', '#aaffc3', '#000075', '#a9a9a9', '#ffffff', '#000000')

colvec02 <- colvec01[c(1,2,4,5,6,7,10)]
pchvec01 <- c(rep(16, 3),
              rep(15, 3),
              17)

# 8 2.5x2.5 square plots organized into 4 rows of paired plots by 'challenge_id'
pdf(file = paste0(user_arguments[2],
                  "/",
                  "initial_plots_a.pdf"),
    height = 10,
    width = 5)

layout(mat = matrix(data = 1:8,
                    nrow = 4,
                    ncol = 2,
                    byrow = TRUE))

par(mar = c(4,3,3,1), mgp = c(1.75,0.65,0))

plot(x = luca_vals[2, , drop = TRUE],
     y = luca_vals[4, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Evaluated Trees",
     ylab = "Incorrect Tree Fraction")
AddArrow(x = c(0.85, 0.95),
         y = c(0.15, 0.05),
         label_pos = 3)

plot(x = luca_vals[3, , drop = TRUE],
     y = luca_vals[1, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Averge NRF Distance",
     ylab = "Number of Pairs")
AddArrow(x = c(0.15, 0.05),
         y = c(0.85, 0.95),
         label_pos = 1)

mtext(challenge_set[1],
      line = 1)

plot(x = bacteria_vals[2, , drop = TRUE],
     y = bacteria_vals[4, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Evaluated Trees",
     ylab = "Incorrect Tree Fraction")
plot(x = bacteria_vals[3, , drop = TRUE],
     y = bacteria_vals[1, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Averge NRF Distance",
     ylab = "Number of Pairs")

mtext(challenge_set[2],
      line = 1)

plot(x = eukaryota_vals[2, , drop = TRUE],
     y = eukaryota_vals[4, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Evaluated Trees",
     ylab = "Incorrect Tree Fraction")
plot(x = eukaryota_vals[3, , drop = TRUE],
     y = eukaryota_vals[1, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Averge NRF Distance",
     ylab = "Number of Pairs")

mtext(challenge_set[3],
      line = 1)

plot(x = fungi_vals[2, , drop = TRUE],
     y = fungi_vals[4, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Evaluated Trees",
     ylab = "Incorrect Tree Fraction")
plot(x = fungi_vals[3, , drop = TRUE],
     y = fungi_vals[1, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Averge NRF Distance",
     ylab = "Number of Pairs")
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

mtext(text = challenge_set[4],
      line = 1)

dev.off()

fig <- image_read_pdf(path = paste0(user_arguments[2],
                                    "/",
                                    "initial_plots_a.pdf"),
                      pages = 1L,
                      density = 300L)
image_write(image = fig,
            path = paste0(user_arguments[2],
                          "/",
                          "initial_plots_a.png"),
            format = "png")

