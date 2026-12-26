# Evaluation Strategy

## 1. Objective

Evaluate the accuracy, reliability, efficiency, and operational
value of the Nordic Freight Intelligence Platform through
reproducible experiments.

## 2. Evaluation Datasets

Synthetic datasets will simulate Nordic freight operations,
including:

- Customers and booking requests
- Shipments and transportation events
- Supporting documents
- NVIT and Digitoll scenarios
- Operational exceptions
- External system records
- Integration failures

Dataset generation will use configurable parameters and
fixed random seeds to support reproducibility.

Development and evaluation datasets will be separated.
Related shipment records will remain within the same split
to prevent data leakage.

## 3. Ground Truth

Each evaluation scenario will include expected outcomes:

- Expected documentation readiness status
- Expected validation failures
- Expected exception categories
- Expected reconciliation results
- Expected investigation findings
- Permitted and prohibited operational actions

Ground-truth labels will be derived from documented test
requirements and reviewed independently of the evaluated
workflow implementation.

## 4. Baseline Methods

The evaluation will compare appropriate approaches:

- Baseline A: Basic completeness validation
- Baseline B: Deterministic business-rule validation
- Proposed system: Integrated validation, automation,
  and AI-assisted investigation

Each comparison will use equivalent inputs and tasks.
AI capabilities will be evaluated separately to measure
their additional contribution.

## 5. Evaluation Metrics

### 5.1. Information Extraction

- Field-level accuracy
- Precision, recall, and F1-score
- Missing-field detection
- Unsupported-value generation rate

### 5.2. Validation and Exception Detection

- Precision
- Recall
- F1-score
- False-positive rate
- False-negative rate
- Incorrect readiness classification rate

### 5.3. AI Agent Evaluation

- Answer correctness
- Groundedness
- Citation correctness
- Tool selection accuracy
- Tool argument accuracy
- Appropriate abstention
- Unauthorized action rejection
- Response latency

### 5.4. Workflow and Integration Evaluation

- Workflow execution success rate
- API integration success rate
- Duplicate processing rate
- Error recovery success rate
- Processing latency

### 5.5. Business Performance

- Average processing time
- Manual intervention rate
- Exception resolution time
- Straight-through processing rate
- Estimated administrative workload reduction

Estimated business benefits will be distinguished from
measured technical performance.

## 6. Evaluation Scenarios

Test cases will cover:

- Complete and valid shipments
- Missing information
- Contradictory information
- Duplicate requests
- NVIT documentation exceptions
- Digitoll documentation exceptions
- Conflicting external records
- API failures and timeouts
- Missing investigation evidence
- Unauthorized access and actions
- Duplicate identifiers containing hidden whitespace
- Inconsistent identifier casing and formatting

Regulatory scenarios will use documented, versioned test
rules. Evaluation does not establish legal compliance.

## 7. Experimental Procedure

1. Generate and version synthetic datasets.
2. Define and verify expected outcomes.
3. Execute baseline methods.
4. Execute platform workflows.
5. Collect outputs and execution metrics.
6. Compare outputs against ground truth.
7. Analyze errors and limitations.
8. Document results and improvements.

## 8. Evaluation Artifacts

The repository will maintain:

- Dataset generation scripts
- Synthetic input datasets
- Ground-truth labels
- Test configurations
- Evaluation scripts
- Raw experimental results
- Evaluation reports and visualizations

## 9. Evaluation Status

The [manual intake tests](06-power-automate-workflows.md) and
[Batch B operator tests](07-operator-application.md) cover functional
behavior. The two synthetic operator fixtures are reserved for Batch C
validation testing.

Batch B recorded seven passes and one partial pass. The view tests
confirmed inclusion and descending order. Runtime exclusion and
fresh booking creation after Outlook reference cleanup remain untested.

### 9.1. Integrity Verification

On 2026-12-26, the offline suite recorded 10 passes and 0 failures.
Live metadata verification passed for eight Dataverse tables,
92 expected custom columns, 11 restricted relationships, and
10 active alternate keys. See the [table counts](05-data-model.md).
Optional integration tests and Solution Checker were not run.

Quantitative acceptance targets, dataset sizes, and experimental
performance results remain open.
