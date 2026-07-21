#!/usr/bin/env bash
set -uo pipefail

############################################################
# VEP Cancer Clinical Annotation Pipeline -- GRCh38  (v23)
#
# LIVE now (confirmed present under VEP_dbs/):
#   Custom: ClinVar
#   Plugin: AlphaMissense, REVEL, dbNSFP
#
# PENDING (folder exists but empty, or filename unconfirmed --
# toggle USE_* to true once each is actually downloaded/tabixed):
#   Custom: COSMIC (need to confirm cosmic/vcf/ filename), gnomAD, TOPMed
#   Plugin: CADD, CHASMplus
#
# NOTE on chromosome naming:
#   Your upstream calling (vc_01_bcftools.sh, vc_03_vardict.sh, etc.)
#   uses the RefSeq assembly (GCF_000001405.40 -> contigs like
#   NC_000001.11). The Ensembl VEP cache expects Ensembl-style names
#   (1, 2, ..., X, Y, MT). If your input VCFs still carry RefSeq
#   accessions, VEP will match nothing. Set RENAME_CHRS=true below and
#   point CHR_SYNONYMS at a two-column TSV (RefSeq_accession<TAB>Ensembl_name)
#   -- or pre-convert upstream with `bcftools annotate --rename-chrs`.
############################################################

############################
# Input / Output
############################
INPUT_DIR="/home/mimd/cf_pipeline/ensembl-vep/norm_vcfs"
OUT_DIR="/home/mimd/cf_pipeline/ensembl-vep/vep_data"
LOG_DIR="/home/mimd/cf_pipeline/ensembl-vep/logs"
mkdir -p "$OUT_DIR" "$LOG_DIR"

############################
# VEP configuration
############################
CACHE_DIR="$HOME/.vep"
PLUGIN_DIR="$HOME/.vep/Plugins"        # <-- confirm CHASMplus etc. actually live here
ASSEMBLY="GRCh38"
CACHE_SPECIES_DIR=$(find "$CACHE_DIR/homo_sapiens" -maxdepth 1 -type d -name '*_GRCh38' 2>/dev/null | sort -V | tail -n1)
FASTA=$(find "${CACHE_SPECIES_DIR:-/nonexistent}" -maxdepth 1 -iname '*.dna.toplevel.fa.gz' -o -iname '*.dna_sm.toplevel.fa.gz' 2>/dev/null | head -n1)
FORK=4

# Chromosome-naming fix (see note above)
RENAME_CHRS=false
CHR_SYNONYMS="${DB:-}/chr_synonyms.txt"   # RefSeq -> Ensembl mapping, tab-separated

############################
# Database paths
############################
DB="/home/mimd/cf_pipeline/ensembl-vep/VEP_dbs"

# --- Always-on tracks: files confirmed present in `ls VEP_dbs/*` ---
CLINVAR="${DB}/clinvar/clinvar.vcf.gz"
#ALPHAMISSENSE="${DB}/alphamissense/AlphaMissense_hg38.tsv.gz"
REVEL="${DB}/revel/new_tabbed_revel_grch38.tsv.gz"
# dbNSFP: note there are TWO folders in VEP_dbs -- lowercase "dbnsfp/" (has the
# actual bgzipped+tabixed table) and mixed-case "dbNSFP/" (only has the gene
# annotation file + a download script, no usable plugin input). Point at the
# lowercase one.
DBNSFP="${DB}/dbnsfp/dbNSFP5.3.1a_grch38.gz"

# --- Toggleable tracks: directories exist but are EMPTY in your listing ---
# (cadd/, chasmplus/, gnomAD/, topmed/ all show zero files under `ls VEP_dbs/*`)
# Left as false so the script doesn't hard-fail on check_file(); flip to true
# once you've actually downloaded/tabixed each resource into its folder.
USE_CADD=false
CADD="${DB}/cadd/whole_genome_SNVs.tsv.gz"

USE_CHASMPLUS=false
CHASMPLUS="${DB}/chasmplus/CHASMplus.tsv.gz"

USE_GNOMAD=false
GNOMAD="${DB}/gnomAD/gnomad.genomes.v4.0.sites.vcf.gz"

USE_TOPMED=false
TOPMED="${DB}/topmed/TOPMed_AF.vcf.gz"

# COSMIC: your cosmic/ folder has a vcf/ subdirectory plus many curated TSVs
# (CancerGeneCensus, MutantCensus, ResistanceMutations, etc.) but no bare
# CosmicCodingMuts.vcf.gz at the top level was visible in the listing you
# shared. Point COSMIC at whatever the actual file inside cosmic/vcf/ is
# called (run `ls VEP_dbs/cosmic/vcf/` and fix the filename below), then
# flip USE_COSMIC=true.
USE_COSMIC=false
COSMIC="${DB}/cosmic/vcf/Cosmic_GenomeScreensMutant_v104_GRCh38.vcf"   # <-- CONFIRM this filename

############################
# Helpers
############################
check_file() {
    if [ ! -f "$1" ]; then
        echo "ERROR: missing database file: $1" >&2
        exit 1
    fi
}

echo "Checking VEP cache..."
if [ ! -d "${CACHE_DIR}/homo_sapiens" ]; then
    echo "ERROR: VEP cache missing under ${CACHE_DIR}"
    echo "Install with: vep_install --AUTO cf --SPECIES homo_sapiens --ASSEMBLY GRCh38"
    exit 1
fi

echo "Checking databases..."
# Always-required tracks
check_file "$CLINVAR"
#check_file "$ALPHAMISSENSE"
check_file "$REVEL"
check_file "$DBNSFP"

# Optional tracks -- only enforced if their toggle is on, so a currently-empty
# resource folder (gnomAD/, topmed/, cadd/, chasmplus/) doesn't kill the run
if [ "$USE_COSMIC" = true ]; then check_file "$COSMIC"; fi
if [ "$USE_GNOMAD" = true ]; then check_file "$GNOMAD"; fi
if [ "$USE_TOPMED" = true ]; then check_file "$TOPMED"; fi
if [ "$USE_CADD" = true ]; then check_file "$CADD"; fi
if [ "$USE_CHASMPLUS" = true ]; then check_file "$CHASMPLUS"; fi

echo "Active annotation sources:"
echo "  ClinVar:     yes (custom)"
#echo "  AlphaMissense: yes (plugin)"
echo "  REVEL:       yes (plugin)"
echo "  dbNSFP:      yes (plugin)"
echo "  COSMIC:      $USE_COSMIC"
echo "  gnomAD:      $USE_GNOMAD"
echo "  TOPMed:      $USE_TOPMED"
echo "  CADD:        $USE_CADD"
echo "  CHASMplus:   $USE_CHASMPLUS"

############################
# Gather input VCFs (multi-sample, unlike the single-file originals)
############################
shopt -s nullglob
VCFS=("$INPUT_DIR"/*.vcf.gz)

# bgzip/tabix any plain .vcf that doesn't already have a .gz counterpart
for RAW in "$INPUT_DIR"/*.vcf; do
    GZ="${RAW}.gz"
    if [ ! -f "$GZ" ]; then
        echo "Compressing: $RAW"
        bgzip -c "$RAW" > "$GZ"
        tabix -p vcf "$GZ"
    fi
    VCFS+=("$GZ")
done

# de-duplicate
mapfile -t VCFS < <(printf '%s\n' "${VCFS[@]}" | sort -u)

if [ "${#VCFS[@]}" -eq 0 ]; then
    echo "No VCF files found in $INPUT_DIR"
    exit 1
fi

############################
# Per-sample annotation
############################
for VCF in "${VCFS[@]}"; do
    SAMPLE=$(basename "$VCF" .vcf.gz)
    OUTPUT="${OUT_DIR}/${SAMPLE}_Cancer_VEP_annotation.txt"
    LOG="${LOG_DIR}/${SAMPLE}.vep.log"

    echo "========================================="
    echo "Processing: $SAMPLE"
    echo "========================================="

    (
        set -euo pipefail

        RUN_VCF="$VCF"
        if [ "$RENAME_CHRS" = true ]; then
            if [ ! -f "$CHR_SYNONYMS" ]; then
                echo "RENAME_CHRS=true but synonyms file not found: $CHR_SYNONYMS" >&2
                exit 1
            fi
            RENAMED="${OUT_DIR}/${SAMPLE}.ensembl_chrs.vcf.gz"
            bcftools annotate --rename-chrs "$CHR_SYNONYMS" -Oz -o "$RENAMED" "$VCF"
            tabix -p vcf "$RENAMED"
            RUN_VCF="$RENAMED"
        fi

        # Build custom/plugin args as an array so optional tracks (COSMIC,
        # gnomAD, TOPMed, CADD, CHASMplus -- currently empty/unconfirmed in
        # this dataset) can be toggled on later without editing the vep
        # command itself. Always-on tracks (ClinVar, AlphaMissense, REVEL,
        # dbNSFP) are confirmed present and added unconditionally.
        VEP_ANNOT_ARGS=(
            --custom "${CLINVAR},ClinVar,vcf,exact,0,CLNSIG,CLNDN"
          #  --plugin "AlphaMissense,file=${ALPHAMISSENSE}"
            --plugin "REVEL,${REVEL}"
            --plugin "dbNSFP,${DBNSFP},CADD_phred,SIFT_pred,Polyphen2_HVAR_pred,MutationTaster_pred"
        )
        if [ "$USE_COSMIC" = true ]; then
            VEP_ANNOT_ARGS+=(--custom "${COSMIC},COSMIC,vcf,exact,0,COSMIC_ID,SAMPLE_COUNT")
        fi
        if [ "$USE_GNOMAD" = true ]; then
            VEP_ANNOT_ARGS+=(--custom "${GNOMAD},gnomAD,vcf,exact,0,AF,AC,AN")
        fi
        if [ "$USE_TOPMED" = true ]; then
            VEP_ANNOT_ARGS+=(--custom "${TOPMED},TOPMed,vcf,exact,0,AF")
        fi
        if [ "$USE_CADD" = true ]; then
            VEP_ANNOT_ARGS+=(--plugin "CADD,${CADD}")
        fi
        if [ "$USE_CHASMPLUS" = true ]; then
            VEP_ANNOT_ARGS+=(--plugin "CHASMplus,${CHASMPLUS}")
        fi

        vep \
            -i "$RUN_VCF" \
            -o "$OUTPUT" \
            --cache \
            --offline \
            --dir_cache "$CACHE_DIR" \
            --dir_plugins "$PLUGIN_DIR" \
            --fasta "$FASTA" \
            --assembly "$ASSEMBLY" \
            --mane_select \
            --tab \
            --force_overwrite \
            --fork "$FORK" \
            --canonical \
            --symbol \
            --hgvs \
            --protein \
            --numbers \
            --biotype \
            --everything \
            "${VEP_ANNOT_ARGS[@]}"
    ) > "$LOG" 2>&1

    if [ $? -eq 0 ]; then
        echo "SUCCESS: $SAMPLE -> $OUTPUT"
    else
        echo "FAILED:  $SAMPLE -- see $LOG"
    fi
    echo
done

echo "===================================="
echo "VEP CANCER ANNOTATION COMPLETE"
echo "Outputs: $OUT_DIR"
echo "Logs:    $LOG_DIR"
echo "===================================="
