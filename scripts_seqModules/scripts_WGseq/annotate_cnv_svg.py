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
from urllib.parse import unquote


SVG_NS = "http://w3.org"
ET.register_namespace("", SVG_NS)


def format_gene_entry(attributes_str):
	id_match    = re.search(r'(?:^|;)ID=([^;\n"\']+)', attributes_str)
	locus_match = re.search(r'(?:^|;)locus_tag=([^;\n"\']+)', attributes_str)
	name_match  = re.search(r'(?:^|;)Name=([^;\n"\']+)', attributes_str)
	note_match  = re.search(r'(?:^|;)Note=([^;\n"\']+)', attributes_str)

	id_val    = unquote(id_match.group(1)).strip()    if id_match    else None
	locus_val = unquote(locus_match.group(1)).strip() if locus_match else None
	name_val  = unquote(name_match.group(1)).strip()  if name_match  else None
	note_val  = unquote(note_match.group(1)).strip()  if note_match  else None

	# Normalize ID (strip common "gene-" prefix) to check if Name is redundant
	norm_id = re.sub(r'^gene[-:]', '', id_val, flags=re.IGNORECASE) if id_val else None

	parts = []
	if name_val and name_val != id_val and name_val != norm_id:
		parts.append(name_val)
	if locus_val and locus_val not in parts:
		parts.append(locus_val)
	if not parts and (norm_id or id_val):
		parts.append(norm_id or id_val)

	header = " / ".join(parts) or "Unnamed feature"
	if note_val:
		return f"{header}: {note_val}"
	return header


# ==============================================================================
# --- PASS 1 & 2: Load CDS Notes and Gene Entries from GFF ---
# ==============================================================================
def load_gff(gff_path):
	"""
	Collects all top-level gene features and attaches Note= (or product=)
	from any child/sub-annotation (mRNA, transcript, exon, CDS, etc.)
	linked via Parent= ID hierarchy or coordinate containment within the gene.
	"""
	gene_records = []          # List of dicts: {id, chrom, start, end, attr, notes}
	id_to_gene = {}            # Maps gene ID -> gene record
	child_to_parent = {}       # Maps child feature ID (e.g., mRNA ID) -> parent ID

	# First pass: read all rows to build ID hierarchy and collect genes + sub-annotation notes
	sub_notes_by_parent = {}   # parent_id -> set of notes
	sub_notes_by_span = {}     # chrom -> list of (start, end, note)

	with open(gff_path, 'r') as fh:
		for line in fh:
			cleaned = line.strip()
			if not cleaned or cleaned.startswith("#"):
				continue
			fields = cleaned.split("\t")
			if len(fields) < 9:
				continue

			chrom = fields[0]
			ftype = fields[2]
			start, end = int(fields[3]), int(fields[4])
			attr = fields[8]

			id_match     = re.search(r'(?:^|;)ID=([^;\n"\']+)', attr)
			parent_match = re.search(r'(?:^|;)Parent=([^;\n"\']+)', attr)
			note_match   = re.search(r'(?:^|;)(?:Note|product)=([^;\n"\']+)', attr)

			feat_id = id_match.group(1).strip() if id_match else None
			parents = [p.strip() for p in parent_match.group(1).split(",")] if parent_match else []
			note_val = unquote(note_match.group(1)).strip() if note_match else None

			if feat_id and parents:
				for p in parents:
					child_to_parent[feat_id] = p

			if ftype in ("gene", "pseudogene"):
				rec = {
					'id': feat_id,
					'chrom': chrom,
					'start': start,
					'end': end,
					'attr': attr,
					'notes': set([note_val]) if note_val else set()
				}
				gene_records.append(rec)
				if feat_id:
					id_to_gene[feat_id] = rec
			else:
				# Any sub-annotation (mRNA, transcript, CDS, exon, etc.)
				if note_val:
					for p in parents:
						sub_notes_by_parent.setdefault(p, set()).add(note_val)
					sub_notes_by_span.setdefault(chrom, []).append((start, end, note_val))

	# Resolve multi-level Parent chains (e.g., CDS -> mRNA -> gene)
	for pid, notes in sub_notes_by_parent.items():
		curr = pid
		visited = set()
		while curr and curr not in visited:
			visited.add(curr)
			if curr in id_to_gene:
				id_to_gene[curr]['notes'].update(notes)
				break
			curr = child_to_parent.get(curr)

	# Fallback: attach sub-annotation notes whose coordinates lie inside a gene span
	for rec in gene_records:
		if not rec['notes']:
			for s_start, s_end, s_note in sub_notes_by_span.get(rec['chrom'], []):
				if rec['start'] <= s_start and s_end <= rec['end']:
					rec['notes'].add(s_note)

	# Build final genes_by_chrom lookup
	genes_by_chrom = {}
	for rec in gene_records:
		# Strip any raw Note= before formatting, then append decoded notes cleanly
		base_attr = re.sub(r'(?:^|;)Note=[^;\n"\']*', '', rec['attr'])
		base_label = format_gene_entry(base_attr)
		if rec['notes']:
			full_label = f"{base_label}: {' ; '.join(sorted(rec['notes']))}"
		else:
			full_label = base_label

		genes_by_chrom.setdefault(rec['chrom'], []).append({
			'start': rec['start'],
			'end': rec['end'],
			'label': full_label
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

		# Sort annotations by start/end position.
		overlapping = [
			g for g in candidate_genes
			if start_bp <= g['end'] and end_bp >= g['start']
		]
		overlapping.sort(key=lambda g: (g['start'], g['end']))
		unique_genes = list(dict.fromkeys(g['label'] for g in overlapping))

		cnv_str = "NaN" if math.isnan(b['cnv']) else f"{b['cnv']:.2f}x"

		shape.set("data-title", f"{display_name} Bin")
		shape.set("data-region", f"{display_name}: {start_bp:,} - {end_bp:,} ({bin_len:,} bp)")
		shape.set("data-cnv", f"Copy Number: {cnv_str}")
		if unique_genes:
			shape.set("data-genes", " | ".join(unique_genes))

	# Write ONCE after all shapes are annotated, buffering for speed.
	with open(svg_out, "wb", buffering=16 * 1024 * 1024) as out_fh:
		tree.write(out_fh, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
	main()

