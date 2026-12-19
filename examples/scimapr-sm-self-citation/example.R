library(scimapR)
set.seed(2026)
a <- sm_example_corpus(n_works=60,n_authors=20,seed=4)
a$works$doi <- sprintf("10.0000/example.%03d",1:60)
ix <- rep(1:60,each=3)
to <- (ix+rep(0:2,60))%%60+1
a$references <- data.frame(work_id=a$works$work_id[ix],ref_index=rep(1:3,60),
  cited_work_id=NA_character_,cited_doi=a$works$doi[to],cited_raw=NA_character_)
a <- sm_link_references(a,by="doi",verbose=FALSE)
a$authorships$institution_id <- sample(paste0("group",1:12),nrow(a$authorships),TRUE)
dat <- as.data.frame(a$authorships[c("work_id","author_id","institution_id")])
tab <- purrr::map_dfr(c("author","institution"),function(level) {
  z <- sm_self_citation(a,level=level)
  data.frame(Unit=level,Links=sum(z$by_work$n_citations_received),
             Overlap=sum(z$by_work$n_self_citations),Entities=nrow(z$by_entity))
})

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
