library(scimapR)
set.seed(2026)
corpus <- sm_example_corpus(n_works=300,seed=1)
corpus$authorships$institution_name <- sample(LETTERS[1:4],nrow(corpus$authorships),TRUE)
design <- sm_synth(corpus,treated="A",donors=c("B","C","D"),
                   intervention_year=2020,outcome="count")
dat <- as.data.frame(design$panel[c("unit","year","value")])
wide <- tidyr::pivot_wider(dat,names_from=unit,values_from=value)
wide <- wide[order(wide$year),]
pre <- wide$year<2020
X <- as.matrix(wide[c("B","C","D")])
Y <- wide$A
# Solve least squares on the simplex using only the early years.
fit <- quadprog::solve.QP(crossprod(X[pre,])+diag(1e-8,3),
                           drop(crossprod(X[pre,],Y[pre])),
                           cbind(1,diag(3)),c(1,0,0,0),meq=1)
w <- fit$solution
stopifnot(abs(sum(w)-1)<1e-7,min(w)>-1e-7)
tab <- data.frame(Year=wide$year,Observed=Y,Weighted=drop(X%*%w),
                  Gap=Y-drop(X%*%w))
fig <- ggplot2::ggplot(tab,ggplot2::aes(Year))+
  ggplot2::geom_vline(xintercept=2019.5,linetype=2)+
  ggplot2::geom_line(ggplot2::aes(y=Observed,colour="Series A"),linewidth=1)+
  ggplot2::geom_line(ggplot2::aes(y=Weighted,colour="Weighted"),linewidth=1)+
  ggplot2::scale_colour_manual(values=c("#005c61","#c95328"))+ggplot2::theme_minimal()
ggplot2::ggsave("detail.png", fig, width = 8, height = 4.8, dpi = 130, bg = "white")

# Preserve the coordinates used by the linked charts.
stopifnot(is.data.frame(dat), nrow(dat) > 0, is.data.frame(tab),
          nrow(tab) >= 2, nrow(tab) <= 64, ncol(tab) >= 3,
          ncol(tab) <= 5, !anyDuplicated(tab[[1]]),
          all(vapply(tab[-1], is.numeric, logical(1))),
          all(is.finite(as.matrix(tab[-1]))))
print(tab, row.names = FALSE, digits = 6)
write.csv(dat, "observations.csv", row.names = FALSE)
write.csv(tab, "comparison.csv", row.names = FALSE)

# Keep the tabulated order even for discrete categories.
panels <- utils::stack(tab[-1])
panels$case <- rep(seq_len(nrow(tab)), ncol(tab) - 1L)
at <- unique(round(seq(1, nrow(tab), length.out = min(7, nrow(tab)))))
chart <- ggplot2::ggplot(panels, ggplot2::aes(x = case, y = values)) +
  ggplot2::geom_segment(ggplot2::aes(xend = case, yend = 0),
                        colour = "#93c3c4", linewidth = .85) +
  ggplot2::geom_point(shape = 21, size = 3.2, stroke = .45,
                      fill = "#00756f", colour = "#123942") +
  ggplot2::scale_x_continuous(breaks = at, labels = tab[[1]][at]) +
  ggplot2::facet_wrap(~ ind, scales = "free_y", ncol = 1) +
  ggplot2::labs(x = names(tab)[1], y = NULL) +
  ggplot2::theme_minimal(base_size = 12) +
  ggplot2::theme(strip.text = ggplot2::element_text(hjust = 0, face = "bold"),
                 panel.grid.major.x = ggplot2::element_blank(),
                 panel.grid.minor = ggplot2::element_blank())
ggplot2::ggsave("comparison.png", chart, width = 8.6,
                height = 2.45 * (ncol(tab) - 1), dpi = 145, bg = "white")
if (interactive() && requireNamespace("plotly", quietly = TRUE)) {
  print(plotly::ggplotly(chart))
}
