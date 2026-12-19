library(phenoscapR)
set.seed(2026)
dat <- data.frame(cell_id=1:50,sample_id="one",phenotype=rep(c("A","B"),25),
                  x=runif(50),y=runif(50))
counts <- matrix(rnorm(100),nrow=50,dimnames=list(NULL,c("m1","m2")))
obj <- CreateSpatialObject(counts,dat[c("x","y")],dat[1:3])
d <- as.matrix(dist(dat[c("x","y")]))
edges <- function(r) {
  ix <- which(d<r & upper.tri(d),arr.ind=TRUE)
  data.frame(from=ix[,1],to=ix[,2])
}
tab <- purrr::map_dfr(seq(.05,.35,.025),function(r){
  e <- edges(r)
  graph <- igraph::graph_from_data_frame(e,directed=FALSE,vertices=data.frame(name=1:50))
  data.frame(Radius=r,Edges=nrow(e),Isolates=sum(igraph::degree(graph)==0),
             Components=igraph::components(graph)$no)
})
fig <- SpatialNetworkPlot(obj,edges(.18),dark_theme=FALSE,y_down=FALSE)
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
