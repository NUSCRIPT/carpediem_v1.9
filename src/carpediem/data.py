import os
import pandas as pd
import pathlib


PROJECT = 'cereal'
ALIASES = {
    'resources/edw': 'resources/edw/EDW_June2024',
    'materials': 'materials/cd_june2024',
}


def export(obj, path: pathlib.Path, name: str, format: str = None):
    if path.exists() and not path.is_dir():
        raise ValueError(f"export folder '{path}' is not a directory")
    if not path.exists():
        path.mkdir(parents=True)

    if isinstance(obj, pd.DataFrame):
        if format is None:
            format = 'csv.gz'
        if format in ('csv.gz', 'csv'):
            obj.to_csv(path / f"{name}.{format}")
        elif format == 'parquet':
            obj.to_parquet(path / f"{name}.{format}")
        else:
            raise ValueError(f"unrecognized format '{format}' for pd.DataFrame")


def _settings_from_file():
    """
    Loads settings from settings file.

    Output:
    settings       dict
    """

    home = str(pathlib.Path.home())
    path_to_settings = os.path.join(home, 'Documents', 'data_paths')

    if not os.path.exists(path_to_settings):
        raise EnvironmentError(rf"""
            Could not find directory reserved for settings:
            {path_to_settings}
        """)

    path_to_settings = os.path.join(path_to_settings, f"{PROJECT}.csv")

    if not os.path.exists(path_to_settings):
        raise EnvironmentError(rf"""
            Could not find {PROJECT}.csv file:
            {path_to_settings}
            This file needs to be UTF-8 formatted
            csv file with two columns: key, value
        """)

    settings = pd.read_csv(path_to_settings)

    if not all(settings.columns[:2] == ['key', 'value']):
        raise EnvironmentError(rf"""
            {PROJECT}.csv must start with the two
            columns: key and value.
        """)

    settings = settings.drop_duplicates()

    if any(settings['key'].duplicated()):
        raise EnvironmentError(rf"""
            At least one key within {PROJECT}.csv is
            duplicated and therefore ambiguous.
        """)

    return settings.set_index('key', verify_integrity=True)['value'].to_dict()


class Data(pathlib.Path):
    _flavour = type(pathlib.Path())._flavour

    def __new__(cls, path: pathlib.Path, base: pathlib.Path = None):
        self = super(Data, cls).__new__(cls, path)
        rel_path = str(pathlib.Path(path).relative_to(base))
        if rel_path in ALIASES:
            self = super(Data, cls).__new__(cls, base / ALIASES[rel_path], base=base)

        self.base = base
        return self

    def __getattr__(self, name):
        e = None
        try:
            return super(Data, self).__getattr__(name)
        except AttributeError as error:
            if name.startswith('_'):
                raise
            e = error
        path = self / name
        if path.exists():
            item = Data(path, base=self.base)
            self.__setattr__(name, item)
            return item
        raise e

    def __getitem__(self, name):
        return Data(self / name, base=self.base)


def _init():
    settings = _settings_from_file()
    base = pathlib.Path(settings['base_path'])
    _globals = globals()

    for path in base.iterdir():
        if path.name.startswith('.'):
            continue
        if path.is_dir():
            _globals[path.name] = Data(path, base=base)

_init()
