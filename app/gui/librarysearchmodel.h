#pragma once

#include <QSortFilterProxyModel>

class LibrarySearchModel : public QSortFilterProxyModel
{
    Q_OBJECT
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)

public:
    using QSortFilterProxyModel::QSortFilterProxyModel;

    QString query() const { return m_Query; }

    void setQuery(const QString& query)
    {
        const auto trimmedQuery = query.trimmed();
        if (m_Query == trimmedQuery) {
            return;
        }
        m_Query = trimmedQuery;
        invalidateFilter();
        emit queryChanged();
    }

    Q_INVOKABLE int sourceRow(int row) const { return mapToSource(index(row, 0)).row(); }
    Q_INVOKABLE int visibleRow(int row) const { return mapFromSource(sourceModel()->index(row, 0)).row(); }

signals:
    void queryChanged();

protected:
    bool filterAcceptsRow(int row, const QModelIndex& parent) const override
    {
        const auto* model = sourceModel();
        const int nameRole = model->roleNames().key("name", Qt::DisplayRole);
        return model->index(row, 0, parent).data(nameRole).toString().contains(m_Query, Qt::CaseInsensitive);
    }

private:
    QString m_Query;
};
