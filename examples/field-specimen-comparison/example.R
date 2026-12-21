data(pancreasSCE, package = "cytomapper")
m <- SummarizedExperiment::assay(pancreasSCE, "counts")
d <- as.data.frame(SummarizedExperiment::colData(pancreasSCE))
stopifnot(identical(colnames(m), rownames(d)), !anyDuplicated(colnames(m)))
xy <- as.matrix(d[, c("Pos_X", "Pos_Y")])

set.seed(235)
centres <- tapply(asinh(m["PIN", ]), d$ImageNb, mean)
person <- rep(1:36, 1 + (1:36 %% 5))
obs <- data.frame(person, group = person %% 2, test = person > 24)
u <- rnorm(36, mean(centres), .32)
obs$value <- u[person] + .24*obs$group + rnorm(nrow(obs), sd = .19)
avg <- aggregate(value ~ person + group + test, obs, mean)
summarise <- function(z) {
  model <- lm(value ~ group, z)
  ci <- confint(model, "group")
  data.frame(Series = if (z$test[1]) "Holdout" else "Development",
             Units = nrow(z), Difference = unname(coef(model)[2]),
             Lower = ci[1], Upper = ci[2])
}
tab <- rbind(summarise(subset(avg, !test)), summarise(subset(avg, test)))
stopifnot(sum(tab$Units) == 36)

stopifnot(nrow(obs) > 0, nrow(tab) >= 2, all(is.finite(as.matrix(tab[-1]))))
utils::write.csv(obs, "observations.csv", row.names = FALSE)
utils::write.csv(tab, "comparison.csv", row.names = FALSE)
print(tab, digits = 5)
png("comparison.png", width = 1960, height = 1250, res = 184,
    bg = "#08162c", pointsize = 12)
par(bg = "#08162c", fg = "#557899", col = "#d9effc", col.axis = "#b5d5e5",
    col.lab = "#c6e7fa", col.main = "white", bty = "l", las = 1,
    mar = c(4, 5, 3.4, 1.6), mgp = c(2.6, .6, 0))
ink <- c("#55e6c1", "#ffac69", "#ab96ff", "#4bc8ff", "#fb689b")
pal <- colorRampPalette(c("#08162c", "#433187", "#007f99", "#5de1b6", "#ffe4a0"))
plot(obs$person, obs$value, col = "#aac9e077", pch = 1,
     xlab = "Simulated specimen", ylab = "Mean transformed signal",
     main = "Fields and specimen means")
points(avg$person, avg$value, pch = 19, cex = 1.3, col = ink[avg$group+1])
abline(v = 24.5, col = "white", lty = 2)
legend("topright", c("Group 0", "Group 1"), col = ink[1:2], pch = 19,
       text.col = "white", bty = "n")
invisible(dev.off())
