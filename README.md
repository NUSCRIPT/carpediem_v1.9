# CarpeDiem Dataset

A granular ICU-day dataset from the SCRIPT systems biology center for analyzing critically ill pneumonia patients. This code includes the code we used to pull, join, check, and compile the dataset described and published here on PhysioNet. 

## Overview

CarpeDiem compiles clinical data from patients in the **Successful Clinical Response in Pneumonia Therapy (SCRIPT)** systems biology center, a multi-investigator collaborative group supported by a collaborative U19 award from the NIAID. Data have been deidentified per HIPAA Safe Harbor rules.

## Repository Structure

```
carpediem_v1.9/
├── src/                           #subfolder of scripts
├── 00_daily_labs.sql              # SQL queries for daily lab data
├── 01_parse_daily.ipynb           # Parse daily clinical data
├── 02_cohort_demographics_outcomes.ipynb  # Patient demographics and outcomes
├── 03_join_demo_daily.ipynb       # Join demographics with daily data
├── 04_parse_meds.ipynb            # Parse medication data
├── 05_add_episodes.ipynb          # Add pneumonia episode information
├── 06_add_BALs.ipynb              # Add bronchoalveolar lavage data
├── 07_timepoints.ipynb            # Define clinical timepoints
├── 09_add_sofa.ipynb              # Add SOFA scores
├── 10_descriptive_plots.ipynb     # Generate descriptive visualizations
├── 12_add_immunocompromised_status.ipynb  # Add immunocompromised status
├── 13_pull_resistance.ipynb       # Pull antimicrobial resistance data
├── 14_sankey_replot.ipynb         # Sankey diagram visualizations
├── flow_sankey_WTL.py             # Sankey flow utilities
└── json_pathogen_format.md        # Pathogen data format specification
```

## Building the Dataset

The notebooks should be run in numerical order (01 through 14) to compile and join the source files into the complete CarpeDiem dataset. The pipeline:

1. **Data Parsing** (01-04): Extract and parse daily clinical data, demographics, outcomes, and medications
2. **Data Integration** (03, 05-06): Join demographic data with daily observations and add episode/BAL information
3. **Feature Engineering** (07, 09, 12-13): Add timepoints, SOFA scores, immunocompromised status, and resistance data
4. **Visualization** (10, 14): Generate descriptive plots and outcome flow diagrams

## Resources

- **Demo Data Browser**: [nupulmonary.org](http://nupulmonary.org)
- **Dataset**: [CarpeDiem at PhysioNet](https://physionet.org/)
- **Publication**: Gao, Markov, Stoeger et al., *The Journal of Clinical Investigation*, 2023

## Usage

This dataset combines expert clinician adjudication with granular per-day information to provide a unique tool for examining clinical courses of critically ill pneumonia patients. Our published work uses this dataset to examine the contribution of ventilator-associated pneumonia to patient outcomes.

## Requirements

See `requirements.txt` for Python dependencies.

## Questions & Collaboration

If you have questions, suggestions, or are interested in collaboration, please [open an issue](../../issues).

## About SCRIPT

SCRIPT is a multidisciplinary effort involving investigators across disciplines at Northwestern University, focused on understanding successful clinical responses in pneumonia therapy.