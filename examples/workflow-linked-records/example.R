# Work from a dictionary and a one-to-many table
set.seed(2026)
master <- data.frame(id = 1:48, code = rep(1:4, 12))
lookup <- data.frame(code = 1:4, label = LETTERS[1:4])
visits <- data.frame(id = rep(1:48, each = 3), day = rep(c(0, 7, 28), 48),
                     score = runif(144))
stopifnot(!anyDuplicated(master$id), !anyDuplicated(lookup$code))
print(dplyr::anti_join(master, lookup, by = "code"))
dat <- dplyr::left_join(master, lookup, by = "code", relationship = "many-to-one") |>
  dplyr::left_join(visits, by = "id", relationship = "one-to-many")
stopifnot(nrow(dat) == 144)
first <- dat |> dplyr::group_by(id, label) |>
  dplyr::summarise(event = any(score > .8),
    time = if (any(score > .8)) min(day[score > .8]) else max(day),
    .groups = "drop")
fit <- survival::survfit(survival::Surv(time, event) ~ label, first)
print(summary(fit, times = c(7, 28)))
tab <- first |> dplyr::group_by(label) |>
  dplyr::summarise(Items = dplyr::n(), Events = sum(event),
                   ByDay7 = mean(event & time <= 7), ByDay28 = mean(event))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Separate missing codes from unknown categories
  codes <- c(master$code, NA, 99L)
  print(table(ifelse(is.na(codes),"missing",ifelse(codes %in% lookup$code,"known","other"))))
  stopifnot(!anyDuplicated(lookup$code))

  # 2. Retain the source string alongside every proposed match
  original <- c("A001", "A002", "A00Z", "A002")
  dictionary <- c("A001","A002","A003")
  distance <- adist(original, dictionary)
  print(data.frame(original, exact = match(original,dictionary),
                   alternatives = rowSums(distance == apply(distance,1,min))))

  # 3. Count rows and distinct master records on both sides of the join
  print(c(incoming = nrow(master), joined = nrow(dat), distinct = dplyr::n_distinct(dat$id)))
  stopifnot(all(table(dat$id) == 3), !anyDuplicated(dat[c("id","day")]))

  # 4. Compare observed fractions with the time-based curve at day seven
  km <- summary(fit, times = 7)
  print(data.frame(group = km$strata, cumulative = 1 - km$surv))
  print(tab[c("label","ByDay7")])

  # 5. Project item categories without using the repeated visit rows as independent units
  features <- data.frame(label = factor(first$label), event = factor(first$event),
                         baseline = factor(first$time == 0))
  projection <- FactoMineR::MCA(features, ncp = 2, graph = FALSE)
  print(round(projection$var$contrib, 2))

  # 6. Put individual profiles in separate panels by category
  print(ggplot2::ggplot(dat, ggplot2::aes(day, score, group = id)) +
    ggplot2::geom_line(alpha = .4) + ggplot2::facet_wrap(~ label) +
    ggplot2::geom_hline(yintercept = .8, linetype = 2))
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
