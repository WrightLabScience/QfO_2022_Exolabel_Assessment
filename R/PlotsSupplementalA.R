###### -- create a plot for the supplemental ----------------------------------

library(jsonlite)
library(magick)

# usage:
# Rscript <this_script.R> <directory1> <directory2>
# directory1 should contain a subdirectory for every data set submitted for
# assessment
# directory2 is where the plot from this script should be deposited

# plot a figure specifically for the supplemental information,
# sampled evaluated trees and nRF vs the incorrect tree fraction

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
challenge_luca <- vector(mode = "list",
                         length = length(files01))

for (d1 in seq_along(val_source)) {
  x <- fromJSON(files01[d1])
  challenge_luca[[d1]] <- x[x$challenge_id == "G_STD2_Luca", "metrics"]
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
}

names(luca_vals) <- names(luca_stderr) <- val_source

luca_vals <- as.data.frame(luca_vals)
luca_stderr <- as.data.frame(luca_stderr)

rownames(luca_vals) <- rownames(luca_stderr) <- metric_set

colvec01 <- c('#e6194B', '#3cb44b', '#ffe119', '#4363d8', '#f58231', '#42d4f4', '#f032e6', '#fabed4', '#469990', '#dcbeff', '#9A6324', '#fffac8', '#800000', '#aaffc3', '#000075', '#a9a9a9', '#ffffff', '#000000')

colvec02 <- colvec01[c(1,2,4,5,6,7,10)]
pchvec01 <- c(rep(16, 3),
              rep(15, 3),
              17)

# 8 2.5x2.5 square plots organized into 4 rows of paired plots by 'challenge_id'
pdf(file = paste0(user_arguments[2],
                  "/",
                  "supplemental_plots_a.pdf"),
    height = 2.5,
    width = 6.666)

layout(matrix(data = c(1,1,1,2,2,2,3,3),
              nrow = 1))

par(mar = c(4,3,3,1), mgp = c(1.75,0.65,0), xpd = TRUE)

plot(x = luca_vals[2, , drop = TRUE],
     y = luca_vals[4, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Evaluated Trees",
     ylab = "Incorrect Tree Fraction")
AddArrow(x = c(0.80, 0.90),
         y = c(0.20, 0.10),
         label_pos = 3)

par(mar = c(4,1,3,3))
plot(x = luca_vals[3, , drop = TRUE],
     y = luca_vals[4, , drop = TRUE],
     pch = pchvec01,
     col = colvec02,
     xlab = "Averge nRF Distance",
     ylab = NULL)
AddArrow(x = c(0.20, 0.10),
         y = c(0.20, 0.10),
         label_pos = 3)

plot(0,
     type = "n",
     frame.plot = FALSE,
     xaxt = "n",
     yaxt = "n",
     xlab = "",
     ylab = "")

legend("center",
       legend = c("Exolabel 0.0",
                  "Exolabel 0.2",
                  "Exolabel 0.4",
                  "MCL 1.5",
                  "MCL 2.0",
                  "MCL 4.0",
                  "RBH (no CD)"),
       col = colvec02,
       pch = pchvec01,
       xpd = TRUE)

par(oma = c(0,0,3,0))
mtext("Generalized Species Tree Discordance (LUCA)",
      outer = TRUE,
      line = 1,
      adj = 0.25)

dev.off()

fig <- image_read_pdf(path = paste0(user_arguments[2],
                                    "/",
                                    "supplemental_plots_a.pdf"),
                      pages = 1L,
                      density = 300L)
image_write(image = fig,
            path = paste0(user_arguments[2],
                          "/",
                          "supplemental_plots_a.png"),
            format = "png")


