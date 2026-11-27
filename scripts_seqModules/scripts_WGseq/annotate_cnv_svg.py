#!/usr/bin/env python3
"""
Usage:
  python3 annotate_cnv_svg.py <raw.svg> <annotations.gff> <genome_dir> <cnv_bins_meta.tsv> <out.svg>
"""

import os
import sys
import re
import math
import xml.etree.ElementTree as ET

SVG_NS = "http://w3.org"
ET.register_namespace("", SVG_NS)


def format_gene_entry(attributes_str):
    locus_match = re.search(r'locus_tag=([^;\n"\']+)', attributes_str)
    name_match  = re.search(r'Name=([^;\n"\']+)', attributes_str)
    note_match  = re.search(r'Note=([^;\n"\']+)', attributes_str)

    locus_val = locus_match.group(1).strip() if locus_match else None
    name_val  = name_match.group(1).strip() if name_match else None
    note_val  = note_match.group(1).strip() if note_match else None

    header = " / ".join([p for p in [name_val, locus_val] if p]) or "Unnamed feature"
    if note_val:
        return f"{header}: {note_val}"
    return header


# ==============================================================================
# --- PASS 1 & 2: Load CDS Notes and Gene Entries from GFF ---
# ==============================================================================
def load_gff(gff_path):
    cds_notes_by_coord = {}
    with open(gff_path, 'r') as fh:
        for line in fh:
            cleaned = line.strip()
            if not cleaned or cleaned.startswith("#"):
                continue
            fields = cleaned.split("\t")
            if len(fields) >= 9 and fields[2] == "CDS":
                note_match = re.search(r'Note=([^;\n"\']+)', fields[8])
                if note_match:
                    key = (fields[0], int(fields[3]), int(fields[4]))
                    cds_notes_by_coord.setdefault(key, []).append(note_match.group(1).strip())

    genes_by_chrom = {}
    with open(gff_path, 'r') as fh:
        for line in fh:
            cleaned = line.strip()
            if not cleaned or cleaned.startswith("#"):
                continue
            fields = cleaned.split("\t")
            if len(fields) >= 9 and fields[2] == "gene":
                chrom = fields[0]
                start, end = int(fields[3]), int(fields[4])
                notes = cds_notes_by_coord.get((chrom, start, end), [])
                combined_attr = fields[8]
                if notes:
                    combined_attr += f";Note={'|'.join(sorted(set(notes)))}"
                genes_by_chrom.setdefault(chrom, []).append({
                    'start': start,
                    'end': end,
                    'label': format_gene_entry(combined_attr)
                })
    return genes_by_chrom


# ==============================================================================
# --- PASS 3: Map Chr Index -> Display Label & All Possible GFF seqid Aliases ---
# ==============================================================================
def load_chrom_mappings(genome_dir):
    """
    Reads figure_definitions.txt and chromosome_sizes.txt from genome_dir.
    Returns:
      idx_to_display: { 1: 'contig.006110', ... }
      idx_to_aliases: { 1: ['contig.006110', 'NW_023503284.1', 'Chr1'], ... }
    """
    idx_to_display = {}
    idx_to_aliases = {}

    fig_def_path = os.path.join(genome_dir, "figure_definitions.txt")
    if os.path.isfile(fig_def_path):
        with open(fig_def_path, 'r') as fh:
            for line in fh:
                cleaned = line.strip()
                if not cleaned or cleaned.startswith("#"):
                    continue
                cols = cleaned.split("\t")
                # cols: [0]=Chr, [1]=Use, [2]=Label, [3]=Name
                if len(cols) >= 4:
                    chr_idx = int(cols[0])
                    label   = cols[2].strip()
                    acc     = cols[3].strip()
                    idx_to_display[chr_idx] = label
                    idx_to_aliases.setdefault(chr_idx, [])
                    for alias in (label, acc):
                        if alias and alias != "*" and alias not in idx_to_aliases[chr_idx]:
                            idx_to_aliases[chr_idx].append(alias)

    sizes_path = os.path.join(genome_dir, "chromosome_sizes.txt")
    if os.path.isfile(sizes_path):
        with open(sizes_path, 'r') as fh:
            for line in fh:
                cleaned = line.strip()
                if not cleaned or cleaned.startswith("#"):
                    continue
                cols = cleaned.split("\t")
                # cols: [0]=Chr, [1]=size(bp), [2]=name
                if len(cols) >= 3:
                    chr_idx = int(cols[0])
                    name    = cols[2].strip()
                    idx_to_display.setdefault(chr_idx, name)
                    idx_to_aliases.setdefault(chr_idx, [])
                    if name and name not in idx_to_aliases[chr_idx]:
                        idx_to_aliases[chr_idx].append(name)

    return idx_to_display, idx_to_aliases


# ==============================================================================
# --- PASS 4: Match Black Bin Shapes (<polygon> or <path>) in SVG ---
# ==============================================================================
def has_black_fill(elem, parent_map):
    curr = elem
    while curr is not None:
        fill = curr.attrib.get("fill", "").lower().replace(" ", "")
        style = curr.attrib.get("style", "").lower().replace(" ", "")
        if (
            fill in ("#000000", "#000", "black", "rgb(0,0,0)")
            or "fill:#000000" in style
            or "fill:#000" in style
            or "fill:rgb(0,0,0)" in style
        ):
            return True
        if fill and fill != "none":
            return False
        curr = parent_map.get(curr)
    return False


def find_bin_shapes(root):
    parent_map = {c: p for p in root.iter() for c in p}
    shapes = []
    for elem in root.iter():
        tag = elem.tag.split("}")[-1]
        if tag == "polygon":
            pts = elem.attrib.get("points", "").strip().split()
            if len(pts) in (4, 5) and has_black_fill(elem, parent_map):
                shapes.append(elem)
        elif tag == "path":
            d = elem.attrib.get("d", "").strip()
            if d.endswith(("Z", "z")) and has_black_fill(elem, parent_map):
                cmds = re.findall(r'[MLHVmlhv]', d)
                if len(cmds) in (4, 5):
                    shapes.append(elem)
    return shapes


def main():
    if len(sys.argv) != 6:
        sys.stderr.write(
            "Usage: python3 annotate_cnv_svg.py <raw.svg> <genes.gff> <genome_dir> <cnv_bins_meta.tsv> <out.svg>\n"
        )
        sys.exit(1)

    svg_in, gff_file, genome_dir, bins_tsv, svg_out = sys.argv[1:6]

    idx_to_display, idx_to_aliases = load_chrom_mappings(genome_dir)
    genes_by_chrom = load_gff(gff_file)

    bins = []
    with open(bins_tsv, 'r') as fh:
        for line in fh:
            cleaned = line.strip()
            if not cleaned or cleaned.startswith("#"):
                continue
            c_idx, start_bp, end_bp, cnv_val = cleaned.split("\t")[:4]
            cnv_clean = cnv_val.strip().upper()
            try:
                cnv_float = float('nan') if cnv_clean in ('NA', 'NAN', 'NULL', '.') else float(cnv_clean)
            except ValueError:
                cnv_float = float('nan')

            bins.append({
                'chrom_idx': int(c_idx),
                'start': int(start_bp),
                'end': int(end_bp),
                'cnv': cnv_float
            })

    tree = ET.parse(svg_in)
    root = tree.getroot()

    bin_shapes = find_bin_shapes(root)
    if len(bin_shapes) != len(bins):
        sys.stderr.write(
            f"Warning: Found {len(bin_shapes)} black shapes in SVG vs {len(bins)} bins in {bins_tsv}.\n"
        )

    for shape, b in zip(bin_shapes, bins):
        chr_idx = b['chrom_idx']
        display_name = idx_to_display.get(chr_idx, f"Chr{chr_idx}")
        aliases = idx_to_aliases.get(chr_idx, [display_name])

        start_bp, end_bp = b['start'], b['end']
        bin_len = end_bp - start_bp + 1

        # Match against any alias (Label, RefSeq Name, or chromosome_sizes name)
        candidate_genes = []
        for alias in aliases:
            if alias in genes_by_chrom:
                candidate_genes.extend(genes_by_chrom[alias])

        overlapping_genes = []
        for g in candidate_genes:
            if start_bp <= g['end'] and end_bp >= g['start']:
                overlapping_genes.append(g['label'])
        unique_genes = sorted(set(overlapping_genes))

        cnv_str = "NaN" if math.isnan(b['cnv']) else f"{b['cnv']:.2f}x"

        shape.set("data-title", f"{display_name} Bin")
        shape.set("data-region", f"{display_name}: {start_bp:,} - {end_bp:,} ({bin_len:,} bp)")
        shape.set("data-cnv", f"Copy Number: {cnv_str}")
        if unique_genes:
            shape.set("data-genes", " | ".join(unique_genes))

    tree.write(svg_out, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main()

