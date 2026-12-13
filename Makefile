install:
	python -m pip install -r requirements.txt
	python -m pip install -e .

dry-run:
	ga4-etl --config config.yaml --steps raw,staging,mart --dry-run

run:
	ga4-etl --config config.yaml --steps raw,staging,mart

mart:
	ga4-etl --config config.yaml --steps mart

ml:
	ga4-etl --config config.yaml --steps ml
