# Bioinformatics script collection (R / Python / Bash)

![status](https://img.shields.io/badge/status-archive%20of%20standalone%20scripts-lightgrey)
![R](https://img.shields.io/badge/R-276DC3?logo=r&logoColor=white)
![Python](https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-4EAA25?logo=gnubash&logoColor=white)

This is a collection of standalone analysis scripts from earlier projects and coursework: bulk RNA-seq QC and differential expression (DESeq2, edgeR), co-expression networks (WGCNA), plotting templates, ID conversion, a UniProt extraction notebook, an ML notebook on a breast-cancer dataset, microbial diversity plotting, and an early VEP annotation script for somatic variants. The scripts are not one pipeline and are not maintained as reusable tools. Each one documents a method I have used.

---

## 1. Index

| Area | File(s) | What it does |
|---|---|---|
| Read QC | `qc.py` | FastQC + MultiQC over a folder of single- or paired-end FASTQ |
| Bulk RNA-seq (reads → counts) | `Bulk_RNA-seq/Bulk_rna-seq_script(reads_to_count).Rmd` | read processing to a count matrix |
| Differential expression | `deseq2_script.R`, `dseq2_nor_value.R`, `dseq_gene.R`, `edgeR_script.R` | DESeq2 / edgeR DE, normalised values |
| Co-expression | `WGCNA_script.R` | WGCNA modules (input `for_wgcna_project.txt`) |
| Plots | `Plot_scripts/` (bar chart, heatmap, PCA), `heatmap_script.R`, `ok_heatmap.R`, `ok_volcano.R`, `plot.R` | plotting templates |
| Gene IDs / annotation | `gene_annotation.R`, `genename_to_ensembleids.R` | symbol ↔ Ensembl conversion, annotation |
| Data wrangling | `combining_script.R`, `duplicate_row_sum.ipynb`, `01_filteration_for_cytoscape.py`, `miscellaneous_filteration_script.py`, `pair_filtration_script.py` | merging, de-duplication, filtering for Cytoscape |
| Protein data | `uniprot_data_extrct.ipynb` | UniProt data extraction |
| Machine learning | `ML_analysis_breast_cancer.ipynb` | classification on a breast-cancer dataset `[TODO: name the dataset]` |
| Microbiome | `diversity_plot_projectwise.ipynb` | diversity plots per project |
| Variant annotation | `My_pipeline/vep_latest.sh` (+ `norm_vcfs.zip`, `vep_data.zip`, screenshots) | early VEP cancer annotation script (v23, GRCh38; ClinVar, AlphaMissense, REVEL, dbNSFP). Superseded by the annotation step of the cfDNA pipeline. |
| Galaxy | `farha_galaxy_results-20260912T185116Z-1-001.zip` | exported Galaxy results `[TODO: describe]` |
| Practice | `lecture(2)19.R`, `lecture4.R`, `loops practice question.R` | R practice |

---

## 2. Usage and requirements

Each script is self-contained. Read its header, set the input path at the top and run it. Many scripts use hard-coded file names or paths from the machine they were written on. Main packages: DESeq2, edgeR, WGCNA, ggplot2, pheatmap, tidyverse (R); pandas, scikit-learn (Python); FastQC, MultiQC, Ensembl VEP (command line). `[TODO: versions are not recorded]`

## 3. Limitations

- No test data, no environment files and no version pinning: these scripts are a record, not reproducible pipelines.
- `My_pipeline/vep_latest.sh` has absolute paths to the lab workstation and expects a local VEP database folder.
- `My_pipeline/vep_data.zip` and `norm_vcfs.zip` contain variant files. `[Verify they hold no patient-identifiable data before this repository stays public]`

## 4. License

`[TODO: add a LICENSE file, e.g. MIT]`

---

*The previous version of this README (a tool-badge list) is preserved verbatim in [`docs/README_previous.md`](docs/README_previous.md). It could also serve as your GitHub profile README (`Farha-Tarique/Farha-Tarique`).*
