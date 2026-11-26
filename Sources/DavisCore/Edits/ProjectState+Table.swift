import Foundation
import DavisNumerics

public extension ProjectState {
    private func tableOrThrow(_ id: UUID) throws -> Table {
        guard let table = tables[id] else { throw EditError("That table does not exist.") }
        return table
    }
    private func checkColumn(_ table: Table, _ column: Int) throws {
        guard column >= 0 && column < table.columns.count else { throw EditError("That column does not exist.") }
    }
    private func checkRow(_ table: Table, _ row: Int) throws {
        guard row >= 0 && row < table.rowCount else { throw EditError("That row does not exist.") }
    }
    private static func parsed(_ text: String, as values: ColumnValues) -> ColumnValues {
        switch values {
        case .number: return .number([Double(text) ?? .nan])
        case .date: return .date([Double(text) ?? .nan])
        case .text: return .text([text])
        }
    }
    private static func setOne(_ values: inout ColumnValues, row: Int, text: String) throws {
        switch values {
        case .number(var array): guard let value = Double(text) else { if text.isEmpty { array[row] = .nan; values = .number(array); return }; throw EditError("“\(text)” is not a number.") }; array[row] = value; values = .number(array)
        case .date(var array): guard let value = Double(text) else { if text.isEmpty { array[row] = .nan; values = .date(array); return }; throw EditError("“\(text)” is not a date.") }; array[row] = value; values = .date(array)
        case .text(var array): array[row] = text; values = .text(array)
        }
    }
    private static func emptyValues(like values: ColumnValues, count: Int) -> ColumnValues {
        switch values { case .number: return .number([Double](repeating: .nan,count: count)); case .date: return .date([Double](repeating: .nan,count: count)); case .text: return .text([String](repeating: "",count: count)) }
    }
    private static func resized(_ values: ColumnValues, count: Int) -> ColumnValues {
        switch values {
        case .number(var a): if a.count < count { a += [Double](repeating: .nan,count: count-a.count) }; return .number(Array(a.prefix(count)))
        case .date(var a): if a.count < count { a += [Double](repeating: .nan,count: count-a.count) }; return .date(Array(a.prefix(count)))
        case .text(var a): if a.count < count { a += [String](repeating: "",count: count-a.count) }; return .text(Array(a.prefix(count)))
        }
    }

    mutating func setCell(table id: UUID, column: Int, row: Int, text: String) throws {
        var table = try tableOrThrow(id); try checkColumn(table,column); try checkRow(table,row)
        guard case .user = table.columns[column].source else { throw EditError("This column is calculated and cannot be edited.") }
        try Self.setOne(&table.columns[column].values,row: row,text: text)
        table.columns[column].revision += 1; tables[id] = table
    }
    mutating func setValues(table id: UUID, column: Int, values: [Double]) throws {
        var table = try tableOrThrow(id); try checkColumn(table,column)
        guard values.count == table.rowCount else { throw EditError("The number of values does not match the table.") }
        table.columns[column].values = .number(values); table.columns[column].revision += 1; tables[id] = table
    }
    mutating func paste(table id: UUID, at origin: (row: Int, column: Int), rows: [[String]]) throws {
        var table = try tableOrThrow(id)
        guard origin.row >= 0, origin.column >= 0, !rows.isEmpty else { throw EditError("There is nothing to paste.") }
        let neededColumns = origin.column + (rows.map { $0.count }.max() ?? 0), neededRows = origin.row + rows.count
        while table.columns.count < neededColumns { table.columns.append(Column(id: UUID(), name: uniqueColumnName(in: table, base: "\(table.columns.count+1)"), values: .number([Double](repeating:.nan,count: table.rowCount)))) }
        if neededRows > table.rowCount { grow(&table,to:neededRows) }
        for (r,rowValues) in rows.enumerated() { for (c,text) in rowValues.enumerated() { try Self.setOne(&table.columns[origin.column+c].values,row: origin.row+r,text: text); table.columns[origin.column+c].revision += 1 } }
        tables[id]=table
    }
    private func uniqueColumnName(in table: Table, base: String) -> String { Naming.unique(base, existing: Set(table.columns.map { $0.name })) }
    private mutating func grow(_ table: inout Table, to rows: Int) {
        for i in table.columns.indices { table.columns[i].values = Self.resized(table.columns[i].values,count: rows) }
        table.rowCount = rows
    }
    mutating func clear(table id: UUID, rows: Range<Int>? = nil, columns: [Int]? = nil) throws {
        var table = try tableOrThrow(id); let rowRange = rows ?? 0..<table.rowCount
        for column in columns ?? Array(table.columns.indices) {
            try checkColumn(table,column)
            for row in rowRange { try checkRow(table,row); switch table.columns[column].values { case .number(var a): a[row] = .nan; table.columns[column].values = .number(a); case .date(var a): a[row] = .nan; table.columns[column].values = .date(a); case .text(var a): a[row] = ""; table.columns[column].values = .text(a) } }
            table.columns[column].revision += 1
        }; tables[id]=table
    }
    mutating func insertRows(table id: UUID, at index: Int, count: Int) throws {
        var table = try tableOrThrow(id); guard index >= 0,index <= table.rowCount,count > 0 else { throw EditError("The rows cannot be inserted there.") }
        for c in table.columns.indices {
            switch table.columns[c].values {
            case .number(var a): a.insert(contentsOf:[Double](repeating:.nan,count:count),at:index); table.columns[c].values = .number(a)
            case .date(var a): a.insert(contentsOf:[Double](repeating:.nan,count:count),at:index); table.columns[c].values = .date(a)
            case .text(var a): a.insert(contentsOf:[String](repeating:"",count:count),at:index); table.columns[c].values = .text(a)
            }; table.columns[c].revision += 1
        }; table.rowCount += count; tables[id]=table
    }
    mutating func removeRows(table id: UUID, rows range: Range<Int>) throws {
        var table = try tableOrThrow(id); guard range.lowerBound >= 0,range.upperBound <= table.rowCount,!range.isEmpty else { throw EditError("Those rows do not exist.") }
        for c in table.columns.indices {
            switch table.columns[c].values { case .number(var a): a.removeSubrange(range); table.columns[c].values = .number(a); case .date(var a): a.removeSubrange(range); table.columns[c].values = .date(a); case .text(var a): a.removeSubrange(range); table.columns[c].values = .text(a) }
            table.columns[c].revision += 1
        }; table.rowCount -= range.count; tables[id]=table
    }
    mutating func setRowCount(table id: UUID, rows: Int) throws {
        var table = try tableOrThrow(id); guard rows >= 0 else { throw EditError("The row count cannot be negative.") }
        while table.rowCount > rows { try removeRows(table: id, rows: (table.rowCount-1)..<table.rowCount); table = try tableOrThrow(id) }
        if rows > table.rowCount { grow(&table,to:rows) }; tables[id]=table
    }

    @discardableResult mutating func addColumn(table id: UUID, name: String? = nil) throws -> UUID {
        var table = try tableOrThrow(id); let column = Column(id: UUID(),name: uniqueColumnName(in: table,base:name ?? "\(table.columns.count+1)"),values: .number([Double](repeating:.nan,count:table.rowCount)))
        table.columns.append(column); tables[id]=table; return column.id
    }
    @discardableResult mutating func insertColumn(table id: UUID, at index: Int, name: String? = nil) throws -> UUID {
        var table = try tableOrThrow(id); guard index >= 0,index <= table.columns.count else { throw EditError("The column cannot be inserted there.") }
        let column = Column(id: UUID(),name: uniqueColumnName(in: table,base:name ?? "\(table.columns.count+1)"),values: .number([Double](repeating:.nan,count:table.rowCount)))
        table.columns.insert(column,at:index); tables[id]=table; return column.id
    }
    mutating func removeColumns(table id: UUID, columns indexes: [Int]) throws {
        var table = try tableOrThrow(id); for index in indexes { try checkColumn(table,index) }
        for index in indexes.sorted(by:>) { table.columns.remove(at:index) }; tables[id]=table
    }
    mutating func moveColumn(table id: UUID, from: Int, to: Int) throws {
        var table = try tableOrThrow(id); try checkColumn(table,from); guard to >= 0,to < table.columns.count else { throw EditError("The column cannot be moved there.") }
        table.columns.insert(table.columns.remove(at:from),at:to); tables[id]=table
    }
    private mutating func editColumn<T>(table id: UUID, column: Int, keyPath: WritableKeyPath<Column,T>, value: T) throws {
        var table = try tableOrThrow(id); try checkColumn(table,column); table.columns[column][keyPath:keyPath] = value; tables[id]=table
    }
    mutating func setColumnName(table id: UUID,column:Int,name:String) throws {
        var table = try tableOrThrow(id); try checkColumn(table,column); table.columns[column].name = Naming.unique(name,existing:Set(table.columns.enumerated().filter{$0.offset != column}.map{$0.element.name})); tables[id]=table
    }
    mutating func setColumnComment(table id: UUID,column:Int,comment:String) throws { try editColumn(table:id,column:column,keyPath:\.comment,value:comment) }
    mutating func setColumnRole(table id: UUID,column:Int,role:ColumnRole) throws { try editColumn(table:id,column:column,keyPath:\.role,value:role) }
    mutating func setColumnFormat(table id: UUID,column:Int,format:ColumnFormat) throws { try editColumn(table:id,column:column,keyPath:\.format,value:format) }
    mutating func setColumnWidth(table id: UUID,column:Int,width:Double) throws { guard width>0 else { throw EditError("The column width must be positive.") }; try editColumn(table:id,column:column,keyPath:\.width,value:width) }
    mutating func setColumnType(table id: UUID,column:Int,type:String) throws {
        var table = try tableOrThrow(id); try checkColumn(table,column); let rows=table.rowCount
        func nums(_ input:ColumnValues)->[Double] { switch input { case .number(let a),.date(let a): return a; case .text(let a): return a.map{Double($0) ?? .nan} } }
        func texts(_ input:ColumnValues)->[String] { switch input { case .number(let a),.date(let a): return a.map{$0.isNaN ? "" : String($0)}; case .text(let a): return a } }
        switch type { case "number": table.columns[column].values = .number(nums(table.columns[column].values)); case "date": table.columns[column].values = .date(nums(table.columns[column].values)); case "text": table.columns[column].values = .text(texts(table.columns[column].values)); default: throw EditError("Unknown column type.") }
        table.columns[column].values = Self.resized(table.columns[column].values,count:rows); table.columns[column].revision += 1; tables[id]=table
    }
    mutating func mask(table id: UUID,column:Int,rows:Range<Int>) throws { var t=try tableOrThrow(id);try checkColumn(t,column);for r in rows{try checkRow(t,r);t.columns[column].masked.insert(r)};t.columns[column].revision += 1;tables[id]=t }
    mutating func unmask(table id: UUID,column:Int,rows:Range<Int>) throws { var t=try tableOrThrow(id);try checkColumn(t,column);for r in rows{t.columns[column].masked.remove(r)};t.columns[column].revision += 1;tables[id]=t }
    mutating func clearMasks(table id: UUID,column:Int) throws { var t=try tableOrThrow(id);try checkColumn(t,column);t.columns[column].masked=RowSet();t.columns[column].revision += 1;tables[id]=t }

    enum FillKind { case rowNumbers, random(seed: UInt64) }
    mutating func sort(table id: UUID,columns indexes:[Int],by key:Int,ascending:Bool,together:Bool) throws {
        var t=try tableOrThrow(id);try checkColumn(t,key);for i in indexes{try checkColumn(t,i)}
        func val(_ c:Int,_ r:Int)->Double { switch t.columns[c].values { case .number(let a),.date(let a): return a[r]; case .text(let a): return Double(a[r]) ?? .nan } }
        let order=(0..<t.rowCount).sorted{ ascending ? val(key,$0) < val(key,$1) : val(key,$0) > val(key,$1) }
        func reorder(_ input:ColumnValues)->ColumnValues { switch input { case .number(let a): return .number(order.map{a[$0]}); case .date(let a): return .date(order.map{a[$0]}); case .text(let a): return .text(order.map{a[$0]}) } }
        for c in indexes{t.columns[c].values = reorder(t.columns[c].values);t.columns[c].revision += 1};tables[id]=t
    }
    mutating func normalize(table id: UUID,columns indexes:[Int]) throws {
        var t=try tableOrThrow(id);for c in indexes{try checkColumn(t,c);if case .number(var a)=t.columns[c].values{let m=a.map{Swift.abs($0)}.max() ?? 0;if m==0{throw EditError("A column of zeros cannot be normalized.")};a=a.map{$0/m};t.columns[c].values = .number(a);t.columns[c].revision += 1}else{throw EditError("Only numeric columns can be normalized.")}};tables[id]=t
    }
    mutating func fill(table id: UUID,columns indexes:[Int],with kind:FillKind) throws {
        var t=try tableOrThrow(id);var rng=SplitMix64(seed:0);if case .random(let seed)=kind{rng=SplitMix64(seed:seed)}
        for c in indexes{try checkColumn(t,c);var a=[Double](repeating:0,count:t.rowCount);for r in 0..<t.rowCount{switch kind{case .rowNumbers:a[r]=Double(r+1);case .random:a[r]=rng.uniform()}};t.columns[c].values = .number(a);t.columns[c].revision += 1};tables[id]=t
    }
}
