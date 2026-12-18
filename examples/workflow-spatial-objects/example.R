# A labelled grid, a feature table and a neighbourhood check
set.seed(2026)
labels <- matrix(0L, 80, 80)
centres <- expand.grid(x = seq(10, 70, 20), y = seq(10, 70, 20))
for(i in 1:nrow(centres)) {
  p <- centres[i, ]
  labels[p$y + (-3:3), p$x + (-3:3)] <- i
}
mask <- segmantR::new_sg_mask(labels)
dat <- transform(centres, area = as.vector(table(labels)[-1]),
                 value = ifelse(x <= 30, .7, .3) + rnorm(16, 0, .1))
stopifnot(all(dat$area == 49), max(mask$labels) == nrow(dat))
calls <- gatekeepR::gk_fixed_threshold_calls(
    matrix(dat$value, ncol = 1, dimnames = list(as.character(1:16), "signal")),
    c(signal = .5), c(signal = TRUE))
dat$high <- calls[, 1] == "HIGH"
d <- data.table::data.table(sample_id = "one", cell_id = 1:16, x = dat$x, y = dat$y)
nn <- phenoscapR::nearest_neighbours(d, k = 3)
distances <- as.matrix(sf::st_distance(sf::st_as_sf(dat, coords = c("x", "y"))))
diag(distances) <- Inf
check <- apply(distances, 1, function(x) mean(sort(x)[1:3]))
stopifnot(max(abs(nn$nn_distance - check)) < 1e-6)
edges <- distances <= 21
score <- function(h) rowSums(edges * outer(h,h,"=="))/rowSums(edges)
ref <- replicate(500, score(sample(dat$high)))
tab <- data.frame(Object = 1:16, Distance = check, Degree = rowSums(edges),
  Similar = score(dat$high), Expected = rowMeans(ref))
print(kmeans(tab[c("Distance","Degree","Similar")], 2)$cluster)

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Add a bridge between two objects and count the remaining connected regions
  count <- function(m) max(EBImage::bwlabel(EBImage::Image(1*(m>0))))
  bridge <- labels
  bridge[10,14:26] <- 1
  print(c(before=count(labels),after=count(bridge)))
  stopifnot(count(labels)==16,count(bridge)==15)

  # 2. Rebuild centroids from pixel addresses in row-column order
  addresses <- which(labels>0,arr.ind=TRUE)
  objects <- aggregate(addresses,list(id=labels[addresses]),mean)
  stopifnot(all(objects$col==dat$x),all(objects$row==dat$y))

  # 3. Derive one threshold on the upper rows and mark a constant channel unavailable
  train <- dat$y <= 30
  cut <- median(dat$value[train])
  x <- cbind(signal=dat$value,constant=rep(1,nrow(dat)))
  rownames(x) <- paste0("object",seq_len(nrow(x)))
  states <- gatekeepR::gk_fixed_threshold_calls(x,c(signal=cut,constant=1),
                                                c(signal=TRUE,constant=FALSE))
  print(table(states[!train,1],states[!train,2]))

  # 4. Compare the topology at three radii before normalising by degree
  print(sapply(c(19,21,29),function(radius) {
    degree <- rowSums(distances <= radius)
    c(isolated=sum(degree==0),average=mean(degree))
  }))

  # 5. Retain the joint permutation for the image-level comparison
  null <- colMeans(ref)
  observed <- mean(tab$Similar)
  print(c(observed=observed, expected=mean(null),
          tail=(1+sum(null>=observed))/(length(null)+1)))

  # 6. Compare two radii with a fixed two-group clustering rule
  neighbour_group <- function(radius) {
    link <- distances <= radius
    share <- as.vector(link %*% as.numeric(dat$high))/rowSums(link)
    kmeans(matrix(share,ncol=1),centers=2,nstart=10)$cluster
  }
  print(sapply(c(21,29),function(radius)
    mclust::adjustedRandIndex(neighbour_group(radius),dat$x <= 30)))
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
