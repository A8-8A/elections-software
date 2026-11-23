package com.elections.promoter.finance;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;

public interface ExpenseRepository extends JpaRepository<Expense, Long> {

    @Query("select e from Expense e join fetch e.recordedBy left join fetch e.equipment order by e.spentOn desc, e.id desc")
    List<Expense> findAllDetailed();
}
