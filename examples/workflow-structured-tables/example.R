# Read and check a table at different levels
set.seed(2026)
source <- system.file("extdata", "example.dtable", package = "harbouR")
items <- harbouR::hb_read_table(harbouR::hb_read_dtable(source), "Samples")
values <- as.numeric(items$Concentration)
master <- data.frame(id = seq_along(values), group = rep(LETTERS[1:4], length.out = length(values)))
stopifnot(!anyDuplicated(master$id), all(master$group %in% LETTERS[1:4]))
detail <- expand.grid(id = master$id, batch = 1:3)
detail$value <- values[detail$id] + rnorm(nrow(detail), 0, .1)
detail$value[1] <- NA
dat <- dplyr::left_join(detail, master, by = "id", relationship = "many-to-one")
stopifnot(nrow(dat) == 3*nrow(master))
exceptions <- subset(dat, !is.finite(value))
print(exceptions)
tab <- dat |> dplyr::group_by(group) |>
  dplyr::summarise(Records = dplyr::n(), Observed = sum(is.finite(value)),
    Mean = mean(value, na.rm = TRUE), Missing = sum(!is.finite(value)))
dst <- tempfile(fileext = ".csv")
write.csv(tab, dst, row.names = FALSE)
stopifnot(isTRUE(all.equal(as.data.frame(tab), read.csv(dst), check.attributes = FALSE)))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Preserve the order of the four possible labels
  ordered_group <- factor(master$group,levels=LETTERS[1:4],ordered=TRUE)
  print(table(ordered_group))
  stopifnot(is.numeric(values), all(is.finite(values)))

  # 2. Separate unexpected codes from missing fields in a disposable copy
  codes <- c(master$group,NA,"Z")
  exception <- is.na(codes) | !codes %in% LETTERS[1:4]
  print(data.frame(code=codes[exception], missing=is.na(codes[exception])))

  # 3. Reconstruct the third batch as an append and reconcile compound keys
  again <- dplyr::bind_rows(subset(dat,batch<3),subset(dat,batch==3))
  stopifnot(!anyDuplicated(again[c("id","batch")]),nrow(again)==nrow(dat))
  print(dplyr::anti_join(detail,again,by=c("id","batch")))

  # 4. Keep defined groups with zero observations in the denominator table
  valid <- subset(again,is.finite(value))
  present <- table(factor(valid$group,levels=LETTERS[1:4]))
  print(present)
  stopifnot(sum(present)==sum(tab$Observed))

  # 5. Compare the first missing value to a record omitted entirely
  absent <- dat[-1,]
  print(dplyr::anti_join(detail,absent,by=c("id","batch")))
  print(table(dat$group,complete.cases(dat)))

  # 6. Restore the full category order after the CSV round trip
  restored <- read.csv(dst)
  restored$group <- factor(restored$group,levels=LETTERS[1:4])
  print(ggplot2::ggplot(restored,ggplot2::aes(group,Observed)) +
    ggplot2::geom_col() + ggplot2::scale_x_discrete(drop=FALSE))
})

# Save inputs, a readable comparison table and a panel for each scale.
stopifnot(nrow(dat) > 0, nrow(tab) > 1, all(is.finite(as.matrix(tab[-1]))))
print(tab, row.names = FALSE, digits = 5)
write.csv(dat, "observations.csv", row.names = FALSE)
write.csv(tab, "comparison.csv", row.names = FALSE)
draw_panels <- function(t) {
  cols <- c("#006F73", "#9B4431", "#494E9D", "#764170")
  old <- par(mfrow = c(ncol(t) - 1, 1), mar = c(3, 5, 2, 1),
             las = 1, fg = "#21434A", col.axis = "#21434A")
  on.exit(par(old))
  rows <- seq_len(nrow(t))
  ticks <- unique(round(seq(1, nrow(t), length.out = min(7, nrow(t)))))
  for (j in seq_len(ncol(t) - 1)) {
    y <- t[[j + 1]]
    plot(rows, y, type = "n", xlab = "", ylab = "", xaxt = "n",
         bty = "n", ylim = range(c(0, y)))
    abline(h = axTicks(2), col = "#DFE9E9")
    axis(1, at = ticks, labels = t[[1]][ticks], tick = FALSE)
    segments(rows, 0, rows, y, col = cols[j], lwd = 2)
    points(rows, y, pch = 19, cex = 1.3, col = cols[j])
    title(main = names(t)[j + 1], adj = 0, col.main = cols[j])
  }
}
png("comparison.png", width = 1120, height = 340 * (ncol(tab) - 1),
    res = 130, bg = "white")
draw_panels(tab)
dev.off()
# Compare table columns on separate scales in ggplot2.
series <- stack(tab[-1])
series$row <- rep(seq_len(nrow(tab)), ncol(tab) - 1)
view <- ggplot2::ggplot(series, ggplot2::aes(x = row, y = values)) +
  ggplot2::geom_segment(ggplot2::aes(xend = row, yend = 0), colour = "#80BDB5") +
  ggplot2::geom_point(colour = "#006F73", size = 2) +
  ggplot2::facet_wrap(~ ind, scales = "free_y") +
  ggplot2::labs(x = "Row in comparison table", y = NULL) +
  ggplot2::theme_minimal()
print(view)
if (interactive() && requireNamespace("plotly", quietly = TRUE)) {
  print(plotly::ggplotly(view))
}
