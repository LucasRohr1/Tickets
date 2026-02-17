"use client";
import React from "react";

interface InputFieldProps {
  label: string;
  placeholder: string;
  value: string | number;
  type?: string;
  onChange: (e: React.ChangeEvent<HTMLInputElement>) => void;
}

export default function InputField({ 
  label, 
  placeholder, 
  value, 
  type = "text", 
  onChange 
}: InputFieldProps) {

  const inputId = label.toLowerCase().replace(/\s+/g, "-");
  const isDateTimeLocal = type === "datetime-local";
  const inputClasses = `w-full bg-[#1a1a1a] border border-gray-700 rounded-lg px-4 py-2 text-white 
    placeholder:text-gray-500 focus:outline-none focus:border-yellow-500 
    transition-colors duration-200 
    ${isDateTimeLocal ? "[&::-webkit-calendar-picker-indicator]:invert [&::-webkit-calendar-picker-indicator]:cursor-pointer" : ""}`;

  return (
    <div className="w-full flex flex-col gap-2">
      <label 
        htmlFor={inputId} 
        className="text-sm font-medium text-gray-300"
      >
        {label}
      </label>
      <input
        id={inputId}
        type={type}
        value={value}
        onChange={onChange}
        placeholder={placeholder}
        className={inputClasses}
        required
      />
    </div>
  );
}